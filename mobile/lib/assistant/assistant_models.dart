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

/// The preview and the message share the same immutable JSON string.
final class ConsentSnapshot {
  ConsentSnapshot._(this.callId, this.turnId, this.preview);
  factory ConsentSnapshot.month(
    String callId,
    String turnId,
    MonthSummary summary,
    DateTime asOf,
  ) {
    final start = DateTime.tryParse('${summary.month}-01');
    if (start == null ||
        monthKey(start) != summary.month ||
        start.isAfter(asOf) ||
        start.isBefore(DateTime(asOf.year - 1, asOf.month))) {
      throw const FormatException('Invalid summary period');
    }
    return ConsentSnapshot._(
      callId,
      turnId,
      jsonEncode({
        'ok': true,
        'scope': 'personal',
        'currency': 'INR',
        'period': {
          'start': day(start),
          'endExclusive': day(DateTime(start.year, start.month + 1)),
          'asOf': day(asOf),
        },
        'spentPaise': summary.spentPaise,
        'budgetPaise': summary.budgetPaise,
        'remainingPaise': summary.remainingPaise,
        'outstandingPaise': summary.outstandingPaise,
      }),
    );
  }
  final String callId, turnId, preview;
  AssistantToolResult decide({
    required String activeTurnId,
    required bool approved,
  }) => approved && activeTurnId == turnId
      ? AssistantToolResult._(callId, preview)
      : AssistantToolResult.denied(callId);
}

final class AssistantToolResult extends ChatMessage {
  const AssistantToolResult._(this.callId, this.content);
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

enum DraftState { editing, confirming, uncertain, committed }

final class DraftBatch {
  DraftBatch(
    this.id,
    this.date,
    Iterable<DraftItem> items, {
    this.vendor,
    this.state = DraftState.editing,
    this.validationError,
  }) : items = List.unmodifiable(items);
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
