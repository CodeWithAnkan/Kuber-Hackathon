import 'assistant_response.dart';
import 'assistant_config.dart';
import 'assistant_models.dart';

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef LocalExchange = ({
  String turnId,
  String question,
  String answer,
  DateTime savedAt,
  ReplyContent content,
});

/// Display history only. Never serialize it into ChatTurn. No tool messages,
/// raw audio, session secrets or serialized ledger rows are stored here.
final class AssistantHistory {
  AssistantHistory(
    Uri origin, {
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage,
       _key = 'kuber.ai.history.v1.${origin.origin}';
  final FlutterSecureStorage _storage;
  final String _key;
  static const maxExchanges = 20, maxBytes = 65536;
  Future<void> _pending = Future.value();

  Future<List<LocalExchange>> _read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return const [];
    try {
      if (utf8.encode(raw).length > maxBytes) throw const FormatException();
      final data = jsonDecode(raw) as List;
      if (data.length > maxExchanges) throw const FormatException();
      return List<LocalExchange>.unmodifiable(
        data.map<LocalExchange>(
          (r) => (
            content: ReplyContent.decode(r['content'] ?? {}),
            turnId: r['id'] as String,
            question: r['q'] as String,
            answer: r['a'] as String,
            savedAt: DateTime.parse(r['at'] as String),
          ),
        ),
      );
    } on FormatException {
      return const [];
    } on ArgumentError {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<List<LocalExchange>> load() async {
    await _pending;
    return _read();
  }

  Future<void> _queue(Future<void> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.catchError((Object _) {});
    return next;
  }

  Future<void> append({
    required String turnId,
    required String question,
    required String answer,
    ReplyContent content = const ReplyContent(AssistantLanguage.english),
    bool replace = false,
  }) => _queue(() async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(turnId) ||
        question.trim().isEmpty ||
        answer.trim().isEmpty)
      throw const FormatException('Invalid chat entry');
    final rows = [...await _read()];
    final index = rows.indexWhere((r) => r.turnId == turnId);
    if (!replace && index >= 0) return;
    if (replace && index < 0) throw StateError('Conversation expired');
    final row = (
      content: content,
      turnId: turnId,
      question: question,
      answer: answer,
      savedAt: index < 0 ? DateTime.now().toUtc() : rows[index].savedAt,
    );
    if (index < 0) {
      rows.add(row);
    } else {
      rows[index] = row;
    }
    while (rows.isNotEmpty) {
      final encoded = jsonEncode(
        rows
            .map(
              (r) => {
                'content': r.content.encode(),
                'id': r.turnId,
                'q': r.question,
                'a': r.answer,
                'at': r.savedAt.toIso8601String(),
              },
            )
            .toList(),
      );
      if (rows.length <= maxExchanges &&
          utf8.encode(encoded).length <= maxBytes) {
        await _storage.write(key: _key, value: encoded);
        return;
      }
      // Never evict a draft that is still awaiting review or recovery.
      final removable = rows.indexWhere(
        (r) =>
            r.turnId != turnId &&
            r.content.draft?.state != DraftState.editing &&
            r.content.draft?.state != DraftState.confirming,
      );
      if (removable < 0)
        throw const FormatException('History capacity reached');
      rows.removeAt(removable);
    }
    throw const FormatException('Chat entry too large');
  });
  Future<void> clear() => _queue(() => _storage.delete(key: _key));
}
