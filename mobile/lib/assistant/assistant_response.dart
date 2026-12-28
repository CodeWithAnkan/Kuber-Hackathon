import 'dart:convert';

import '../ledger.dart';

import 'package:drift/drift.dart' show Variable;

import 'assistant_models.dart';
import 'assistant_config.dart';
import 'assistant_strings.dart';
import 'assistant_tools.dart';

/// Local display data only. Never implements ChatMessage.
final class Report {
  final String name;
  final Map<String, dynamic> data;
  Report(this.name, this.data);
  factory Report.from(
    ConsentSnapshot snapshot, [
    Map<String, dynamic>? details,
  ]) => Report(snapshot.call.name, {
    ...jsonDecode(snapshot.preview) as Map<String, dynamic>,
    ...?details,
  });
  Map<String, dynamic> encode() => {'name': name, 'data': data};
  int? get percent {
    final budget = data['budgetPaise'];
    if (budget is! int || budget <= 0) return null;
    return ((BigInt.from(data['spentPaise'] as int) * BigInt.from(100)) ~/
            BigInt.from(budget))
        .toInt();
  }

  String explain(AssistantLanguage lang) {
    final w = lang.tr;
    String value(String key, String field) =>
        w(key) + ' ' + lang.amount(data[field]);
    if (data.containsKey('targetPaise')) {
      return [
        if (data['partial'] == true && data['period'] != null)
          w('partial') + ' · ' + lang.monthLabel(data['period']['start']) + '.'
        else if (data['period'] case final Map range)
          lang.monthLabel(range['start']) + '.',
        if (data['commitments'] != null && data['potentialReductionPaise'] > 0)
          w('idea'),
        if (data['potentialReductionPaise'] == 0)
          w('protected')
        else
          w('couldSave', lang.amount(data['potentialReductionPaise'])),
        if (data['shortfallPaise'] > 0) value('gap', 'shortfallPaise') + '.',
      ].join(' ');
    }
    if (data.containsKey('overdueCount')) {
      if (lang == AssistantLanguage.english) {
        final n = data['count'];
        return 'You have $n unpaid bill${n == 1 ? '' : 's'}${n > 0 ? ' totaling ' + lang.amount(data['outstandingPaise']) : ''}.' +
            (n == 0
                ? ''
                : data['overdueCount'] > 0
                ? ' ${data['overdueCount']} overdue. Check those first.'
                : ' Nothing is overdue.${data['dueWithin7DaysPaise'] == 0 ? ' Nothing falls due in the next week.' : ''}') +
            (data['dueWithin7DaysPaise'] > 0
                ? ' ${lang.amount(data['dueWithin7DaysPaise'])} is due in the next week.'
                : '');
      }
      if (data['count'] == 0) return w('noBills');
      return w('bills') +
          ' ' +
          lang.digits(data['count'].toString()) +
          '. ' +
          w('billCount', lang.amount(data['outstandingPaise'])) +
          ' ' +
          (data['overdueCount'] == 0
              ? w('clear')
              : w('late') +
                    ' ' +
                    lang.digits(data['overdueCount'].toString())) +
          (data['dueWithin7DaysPaise'] > 0
              ? ' ' + value('soon', 'dueWithin7DaysPaise') + '.'
              : '');
    }
    if (data.containsKey('monthlyPaise'))
      return w('repeat') +
          '. ' +
          value('month', 'monthlyPaise') +
          ', ' +
          value('year', 'annualPaise') +
          '.';
    if (data.containsKey('currentPaise'))
      return value('before', 'previousPaise') +
          ', ' +
          value('now', 'currentPaise') +
          '.';
    final rows = List<Map>.from(data['categories'] ?? [])
      ..sort((a, b) => b['spentPaise'].compareTo(a['spentPaise']));
    final top = rows
        .take(2)
        .takeWhile(
          (e) =>
              e['spentPaise'] > 0 &&
              assistantCategories.contains(e['category']),
        )
        .map((e) => lang.categoryName(e['category']))
        .join(', ');
    if (lang == AssistantLanguage.english && percent != null) {
      final remaining = data['remainingPaise'] as int;
      final sentence = remaining < 0
          ? 'You’re ${lang.amount(-remaining)} over budget.'
          : 'You’ve used $percent% of your budget, leaving ${lang.amount(remaining)}.';
      final names = rows
          .take(2)
          .takeWhile(
            (e) =>
                e['spentPaise'] > 0 &&
                assistantCategories.contains(e['category']),
          )
          .map((e) => lang.categoryName(e['category']))
          .toList();
      if (names.isEmpty) return sentence;
      if (rows.length > 1 && rows[0]['spentPaise'] == rows[1]['spentPaise'])
        return sentence;
      return '$sentence ${names.first} is your biggest expense${names.length == 1 ? '' : ', followed by ' + names.last}.';
    }
    return [
      if (percent case final p?) ...[
        w('used', lang.digits('$p%')),
        data['remainingPaise'] < 0
            ? w('over') + ' ' + lang.amount(-data['remainingPaise']) + '.'
            : w('room', lang.amount(data['remainingPaise'])),
      ] else ...[
        lang == AssistantLanguage.english
            ? value('spent', 'spentPaise') + '.'
            : w('outflow', lang.amount(data['spentPaise'])),
        if (data.containsKey('budgetPaise')) w('unset') + '.',
      ],
      if (top.isNotEmpty) w('top', top),
    ].join(' ');
  }
}

class ReplyContent {
  final AssistantLanguage language;
  final List<Report> reports;
  final DraftBatch? draft;
  const ReplyContent(this.language, {this.reports = const [], this.draft});
  // Speak a short takeaway. Never read card rows, merchants or private tags.
  String speech(String answer) {
    if (reports.length == 1 && draft == null) {
      final report = reports.single;
      final data = report.data;
      if (data['targetPaise'] != null && data['potentialReductionPaise'] > 0) {
        final period = data['period'];
        return spoken(
          (period is Map ? language.monthLabel(period['start']) + '. ' : '') +
              language.tr(
                'couldSave',
                language.amount(data['potentialReductionPaise']),
              ) +
              (data['shortfallPaise'] > 0
                  ? ' ' +
                        language.tr('gap') +
                        ' ' +
                        language.amount(data['shortfallPaise']) +
                        '.'
                  : ''),
          language,
        );
      }
      if (report.percent != null && data['remainingPaise'] >= 0) {
        return spoken(
          language.tr('used', '${report.percent}%') +
              ' ' +
              language.tr('room', language.amount(data['remainingPaise'])),
          language,
        );
      }
    }
    return spoken(answer, language);
  }

  Map<String, dynamic> encode() => {
    'lang': language.code,
    'reports': [for (final r in reports) r.encode()],
    if (draft case final d?)
      'draft': {
        'id': d.id,
        'date': day(d.date),
        'vendor': d.vendor,
        'state': d.state.name,
        'items': [
          for (final i in d.items)
            {
              'id': i.operationId,
              if (d.dates.isNotEmpty) 'date': day(d.dateFor(i)),
              'label': i.description,
              'category': i.category,
              'amount': i.amountPaise,
            },
        ],
      },
  };
  factory ReplyContent.decode(Map data) {
    final d = data['draft'];
    return ReplyContent(
      AssistantLanguage.fromCode(data['lang']) ?? AssistantLanguage.english,
      reports: [
        for (final r in data['reports'] ?? [])
          if (ToolName.values.any((t) => t.wire == r['name']))
            Report(r['name'], r['data']),
      ],
      draft: d == null
          ? null
          : DraftBatch(
              d['id'],
              DateTime.parse(d['date']),
              [
                for (final i in d['items'])
                  (
                    operationId: i['id'] as String,
                    description: i['label'] as String,
                    category: i['category'] as String,
                    amountPaise: i['amount'] as int,
                    note: '',
                  ),
              ],
              dates: {
                for (final i in d['items'])
                  if (i['date'] != null)
                    i['id'] as String: DateTime.parse(i['date']),
              },
              vendor: d['vendor'],
              state: DraftState.values.byName(d['state']),
            ),
    );
  }
}

String spoken(String text, AssistantLanguage lang) {
  return asciiDigits(text)
      .replaceAllMapped(RegExp(r'\b(\d\d)-(\d\d)-(\d{4})\b'), (m) {
        final date = DateTime.tryParse('${m[3]}-${m[2]}-${m[1]}');
        if (date == null ||
            date.day != int.parse(m[1]!) ||
            date.month != int.parse(m[2]!))
          return m[0]!;
        return '${date.day} ${monthNames[lang.index][date.month - 1]} ${date.year}';
      })
      .replaceAll(RegExp(r'[*#_`]+'), '')
      .replaceAllMapped(RegExp(r'₹([0-9,]+)(?:\.(\d{2}))?'), (m) {
        final paise = int.tryParse(m[2] ?? '') ?? 0;
        return m[1]!.replaceAll(',', '') +
            ' ' +
            lang.tr('rupees') +
            (paise == 0 ? '' : ' $paise ' + lang.tr('paise'));
      })
      .replaceAll('%', ' ' + lang.tr('pct'))
      .replaceAll(' → ', ', ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

extension DraftReview on DraftBatch {
  DraftBatch revise({
    DateTime? when,
    String? itemId,
    List<DraftItem>? rows,
    DraftState? status,
  }) => DraftBatch(
    id,
    itemId == null ? when ?? date : date,
    dates: {
      for (final i in rows ?? items)
        if (itemId == i.operationId && when != null)
          i.operationId: when
        else if ((itemId != null || when == null) &&
            dates.containsKey(i.operationId))
          i.operationId: dateFor(i),
    },
    rows ?? items,
    state: status ?? state,
    vendor: vendor,
  );

  void validate(DateTime now) {
    if (items.isEmpty ||
        items.length > 10 ||
        items.any(
          (i) =>
              dateFor(i).year < 1900 || day(dateFor(i)).compareTo(day(now)) > 0,
        ) ||
        items.map((i) => i.operationId).toSet().length != items.length)
      throw const FormatException();
    for (final i in items) {
      if (i.operationId.isEmpty ||
          i.amountPaise <= 0 ||
          i.amountPaise > maxPaise ||
          [i.description, i.category].any(
            (v) =>
                v.trim().isEmpty ||
                v.length > 120 ||
                RegExp(r'[\x00-\x1f]').hasMatch(v),
          ))
        throw const FormatException();
    }
  }

  /// The entry IDs survive retries. Refuse collisions or a partial batch.
  Future<bool> persisted(Ledger ledger) async {
    var found = 0;
    for (final i in items) {
      final row = await ledger
          .customSelect(
            'SELECT description,paise,spent_on,tags,vendor FROM expenses WHERE operation_id=?',
            variables: [Variable.withString(i.operationId)],
          )
          .getSingleOrNull();
      if (row == null) continue;
      found++;
      if (row.read<String>('description') != i.description.trim() ||
          row.read<int>('paise') != i.amountPaise ||
          row.readNullable<String>('vendor') != vendor ||
          row.read<String>('spent_on') != day(dateFor(i)) ||
          row.read<String>('tags') != jsonEncode(normalizeTags([i.category])))
        throw StateError('Conflicting expense');
    }
    if (found != 0 && found != items.length)
      throw StateError('Incomplete batch');
    return found > 0;
  }

  Future<void> commit(Ledger ledger) => ledger.transaction(() async {
    validate(DateTime.now());
    if (await persisted(ledger)) return;
    await ledger.spendPurchases([
      for (final i in items)
        (
          date: dateFor(i),
          vendor: vendor,
          item: (
            description: i.description,
            paise: i.amountPaise,
            tags: [i.category],
            note: i.note,
            operationId: i.operationId,
          ),
        ),
    ]);
    if (!await persisted(ledger)) throw StateError('Missing expense');
  });
}
