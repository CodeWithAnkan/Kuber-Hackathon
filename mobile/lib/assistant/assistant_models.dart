import 'dart:convert';
import 'dart:typed_data';

import '../ledger.dart' show day, monthKey;

final class AssistantSession {
  const AssistantSession(this.accessToken, this.expiresAt);
  final String accessToken;
  final DateTime expiresAt;
}

enum FailureCode {
  validation,
  authRequired,
  forbidden,
  tooLarge,
  quotaExhausted,
  rateLimited,
  upstreamBadResponse,
  unavailable,
  timeout,
  offline,
  cancelled,
}

final class AssistantFailure implements Exception {
  const AssistantFailure(
    this.code, {
    this.requestId,
    this.retryAfter,
    this.retryable = false,
  });
  final FailureCode code;
  final String? requestId;
  final Duration? retryAfter;
  final bool retryable;
}

final class VoiceClip {
  VoiceClip(Uint8List bytes)
    : wav = Uint8List.fromList(bytes).asUnmodifiableView();
  final Uint8List wav;
}

final class SpeechAudio {
  SpeechAudio(this.requestId, Uint8List bytes)
    : wav = Uint8List.fromList(bytes).asUnmodifiableView();
  final String requestId;
  final Uint8List wav;
}

final class Transcript {
  const Transcript(
    this.requestId,
    this.transcript,
    this.languageCode, {
    this.languageProbability,
  });
  final String requestId, transcript;
  final String? languageCode;
  final double? languageProbability;
}

final class AssistantToolCall {
  const AssistantToolCall(this.id, this.name, this.arguments);
  final String id, name, arguments;
  Map<String, Object> toJson() => {
    'id': id,
    'type': 'function',
    'function': {'name': name, 'arguments': arguments},
  };
}

sealed class ChatMessage {
  const ChatMessage();
  Map<String, Object?> toJson();
}

final class UserMessage extends ChatMessage {
  const UserMessage(this.content);
  final String content;
  @override
  Map<String, Object> toJson() => {'role': 'user', 'content': content};
}

final class AssistantMessage extends ChatMessage {
  AssistantMessage(this.content, {Iterable<AssistantToolCall> calls = const []})
    : calls = List.unmodifiable(calls);
  final String? content;
  final List<AssistantToolCall> calls;
  @override
  Map<String, Object?> toJson() => {
    'role': 'assistant',
    'content': content,
    if (calls.isNotEmpty) 'tool_calls': calls.map((c) => c.toJson()).toList(),
  };
}

typedef CategoryTotal = ({String category, int spentPaise, int? limitPaise});
typedef ComparisonPeriod = ({DateTime start, DateTime endExclusive, int paise});

Map<String, String> _period(DateTime start, DateTime asOf, [DateTime? end]) => {
  'start': day(start),
  'endExclusive': day(end ?? DateTime(start.year, start.month + 1)),
  'asOf': day(asOf),
};

/// Only typed Personal projections can produce releasable results.
/// The preview and the message share the same immutable JSON string.
final class ConsentSnapshot {
  ConsentSnapshot._(this.call, this.turnId, Map<String, Object?> values)
    : preview = jsonEncode({
        'ok': true,
        'scope': 'personal',
        'currency': 'INR',
        ...values,
      }) {
    if (utf8.encode(preview).length > 16384)
      throw const AssistantFailure(FailureCode.tooLarge);
  }
  final AssistantToolCall call;
  String get callId => call.id;
  final String turnId, preview;
  bool _decided = false, _invalidated = false;
  bool _approved = false;
  bool get approved => _approved && !_invalidated;
  void invalidate() => _invalidated = true;

  factory ConsentSnapshot.month(
    String callId,
    String turnId,
    MonthSummary summary,
    DateTime asOf, {
    AssistantToolCall? source,
  }) {
    final start = DateTime.tryParse('${summary.month}-01');
    if (start == null ||
        monthKey(start) != summary.month ||
        start.isAfter(asOf) ||
        start.isBefore(DateTime(asOf.year - 1, asOf.month))) {
      throw const FormatException('Invalid summary period');
    }
    return ConsentSnapshot._(
      source ??
          AssistantToolCall(
            callId,
            'get_month_summary',
            jsonEncode({'month': summary.month}),
          ),
      turnId,
      {
        'period': _period(start, asOf),
        'spentPaise': summary.spentPaise,
        'budgetPaise': summary.budgetPaise,
        'remainingPaise': summary.remainingPaise,
        'outstandingPaise': summary.outstandingPaise,
      },
    );
  }

  factory ConsentSnapshot.categories(
    AssistantToolCall call,
    String turnId,
    MonthSummary summary,
    DateTime asOf,
    List<CategoryTotal> rows, {
    required bool budget,
  }) => ConsentSnapshot._(call, turnId, {
    'period': _period(DateTime.parse('${summary.month}-01'), asOf),
    'spentPaise': summary.spentPaise,
    if (budget) ...{
      'budgetPaise': summary.budgetPaise,
      'remainingPaise': summary.remainingPaise,
    },
    'categories': [
      for (final row in rows)
        {
          'category': row.category,
          'spentPaise': row.spentPaise,
          if (budget) ...{
            'limitPaise': row.limitPaise,
            'remainingPaise': row.limitPaise == null
                ? null
                : row.limitPaise! - row.spentPaise,
          },
        },
    ],
  });

  factory ConsentSnapshot.outstanding(
    AssistantToolCall call,
    String turnId,
    DateTime asOf, {
    required int total,
    required int count,
    required int overdue,
    required int upcoming,
    required int undated,
  }) => ConsentSnapshot._(call, turnId, {
    'asOf': day(asOf),
    'outstandingPaise': total,
    'count': count,
    'overdueCount': overdue,
    'dueWithin7DaysPaise': upcoming,
    'undatedCount': undated,
  });

  factory ConsentSnapshot.recurring(
    AssistantToolCall call,
    String turnId,
    DateTime asOf, {
    required int monthlyCount,
    required int monthlyPaise,
    required int annualCount,
    required int annualPaise,
  }) => ConsentSnapshot._(call, turnId, {
    'asOf': day(asOf),
    'monthlyCount': monthlyCount,
    'monthlyPaise': monthlyPaise,
    'annualCount': annualCount,
    'annualPaise': annualPaise,
  });

  factory ConsentSnapshot.comparison(
    AssistantToolCall call,
    String turnId,
    DateTime asOf,
    ComparisonPeriod current,
    ComparisonPeriod previous,
  ) {
    final base = BigInt.from(previous.paise);
    final delta = BigInt.from(current.paise) - base;
    final change = base == BigInt.zero
        ? null
        : (delta.abs() * BigInt.from(10000) + base ~/ BigInt.two) ~/ base;
    if (change != null && change > BigInt.from(9007199254740991)) {
      throw const AssistantFailure(FailureCode.tooLarge);
    }
    return ConsentSnapshot._(call, turnId, {
      'current': _period(current.start, asOf, current.endExclusive),
      'previous': _period(previous.start, asOf, previous.endExclusive),
      'currentPaise': current.paise,
      'previousPaise': previous.paise,
      'changeBasisPoints': change == null ? null : delta.sign * change.toInt(),
    });
  }

  factory ConsentSnapshot.savings(
    AssistantToolCall call,
    String turnId,
    DateTime asOf,
    DateTime start,
    SavingsPlan plan,
  ) => ConsentSnapshot._(call, turnId, {
    'period': _period(
      start,
      asOf,
      monthKey(start) == monthKey(asOf)
          ? DateTime(asOf.year, asOf.month, asOf.day + 1)
          : null,
    ),
    'baselinePaise': plan.baselinePaise,
    'targetPaise': plan.targetPaise,
    'potentialReductionPaise': plan.potentialReductionPaise,
    'projectedSpendPaise': plan.projectedSpendPaise,
    'shortfallPaise': plan.shortfallPaise,
    'feasible': plan.feasible,
    'cuts': [
      for (final c in plan.cuts)
        {
          'category': c.category,
          'proposedReductionPaise': c.proposedReductionPaise,
        },
    ],
  });

  AssistantToolResult decide({
    required String activeTurnId,
    required bool approved,
  }) {
    final allow =
        approved && !_invalidated && !_decided && activeTurnId == turnId;
    _decided = true;
    if (allow) _approved = true;
    return allow
        ? AssistantToolResult._(callId, preview, this)
        : AssistantToolResult.denied(callId);
  }
}

final class AssistantToolResult extends ChatMessage {
  const AssistantToolResult._(this.callId, this.content, [this._approval]);
  final ConsentSnapshot? _approval;
  bool matches(String turnId, AssistantToolCall call) {
    if (callId != call.id) return false;
    final snapshot = _approval;
    if (snapshot == null)
      return content == '{"status":"denied"}' ||
          call.name == 'propose_expenses';
    return !snapshot._invalidated &&
        snapshot.turnId == turnId &&
        snapshot.call.name == call.name &&
        snapshot.call.arguments == call.arguments;
  }

  const AssistantToolResult.denied(String callId)
    : this._(callId, '{"status":"denied"}');
  const AssistantToolResult.draftReady(String callId)
    : this._(callId, '{"status":"draft_ready"}');
  final String callId, content;
  @override
  Map<String, Object> toJson() => {
    'role': 'tool',
    'tool_call_id': callId,
    'content': content,
  };
}

final class ChatTurn {
  ChatTurn(this.turnId, this.language, Iterable<ChatMessage> messages)
    : messages = List.unmodifiable(messages);
  final String turnId, language;
  final List<ChatMessage> messages;
  Map<String, Object> toJson() => {
    'turnId': turnId,
    'language': language,
    'messages': messages.map((m) => m.toJson()).toList(),
  };
}

final class AssistantReply {
  const AssistantReply(
    this.requestId,
    this.assistantMessage,
    this.finishReason,
  );
  final String requestId, finishReason;
  final AssistantMessage assistantMessage;
}

typedef DraftItem = ({
  String operationId,
  String description,
  int amountPaise,
  String category,
  String note,
});

enum DraftState { editing, confirming, uncertain, committed, discarded }

final class DraftBatch {
  DraftBatch(
    this.id,
    this.date,
    Iterable<DraftItem> items, {
    this.vendor,
    this.state = DraftState.editing,
    this.validationError,
    Map<String, DateTime> dates = const {},
  }) : items = List.unmodifiable(items),
       dates = Map.unmodifiable(dates);
  final Map<String, DateTime> dates;
  DateTime dateFor(DraftItem item) => dates[item.operationId] ?? date;
  final String id;
  final DateTime date;
  final List<DraftItem> items;
  final String? vendor, validationError;
  final DraftState state;
  int get totalPaise => items.fold(0, (sum, item) => sum + item.amountPaise);
}

typedef SaveReceipt = ({
  String draftId,
  int count,
  int totalPaise,
  DateTime date,
});
typedef MonthSummary = ({
  String month,
  int spentPaise,
  int? budgetPaise,
  int? remainingPaise,
  int outstandingPaise,
});
typedef SavingsCut = ({String category, int proposedReductionPaise});

final class SavingsPlan {
  SavingsPlan(this.baselinePaise, this.targetPaise, Iterable<SavingsCut> cuts)
    : cuts = List.unmodifiable(cuts);
  final int baselinePaise, targetPaise;
  final List<SavingsCut> cuts;
  int get potentialReductionPaise =>
      cuts.fold(0, (sum, cut) => sum + cut.proposedReductionPaise);
  int get projectedSpendPaise => baselinePaise - potentialReductionPaise;
  int get shortfallPaise => targetPaise > potentialReductionPaise
      ? targetPaise - potentialReductionPaise
      : 0;
  bool get feasible => shortfallPaise == 0;
}
