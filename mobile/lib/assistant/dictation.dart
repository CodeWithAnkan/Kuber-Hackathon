import '../ledger.dart';
import 'assistant_config.dart';
import 'purchase_calendar.dart';
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_tools.dart';

typedef VoiceItem = ({
  String? description,
  int paise,
  String? category,
  String? merchant,
  DateTime? date,
});

const _weekdays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

final _amount = RegExp(
  r'^(?:\d+|\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})+,\d{3})(?:\.\d{1,2})?$',
);

int? _spokenPaise(String digits) {
  if (!_amount.hasMatch(digits)) return null;
  return parsePaise(digits.replaceAll(',', ''));
}

DateTime? _resolveDate(Object? token, DateTime local, bool expense) {
  const unclear = AssistantFailure(FailureCode.validation);
  if (token == null) return null;
  if (token is! String) throw unclear;
  DateTime relative(int offset) =>
      DateTime(local.year, local.month, local.day + offset);
  final weekday = _weekdays.indexOf(token) + 1;
  final DateTime? value;
  if (weekday > 0) {
    // Only a completed purchase unambiguously points backwards. When the
    // weekday matches today ask for the exact day in review.
    if (!expense || weekday == local.weekday) return null;
    value = relative(-((local.weekday - weekday) % 7));
  } else if (token == 'today') {
    value = local;
  } else if (token == 'yesterday') {
    value = relative(-1);
  } else if (token == 'tomorrow') {
    value = relative(1);
  } else {
    if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(token)) throw unclear;
    value = DateTime.tryParse(token);
    if (value == null || day(value) != token) throw unclear;
  }
  if (value.year < 1900 || value.year > 2100 || expense && value.isAfter(local))
    throw unclear;
  return value;
}

/// Only editable values. The editor owns operation IDs and all writes.
final class VoiceProposal {
  VoiceProposal._(this.text, this.transcript, Iterable<VoiceItem> items)
    : items = List.unmodifiable(items);
  final String text, transcript;
  final List<VoiceItem> items;

  factory VoiceProposal.parse(
    Map<String, dynamic> data,
    DateTime today, {
    required bool expense,
  }) {
    const bad = AssistantFailure(FailureCode.upstreamBadResponse);
    const unclear = AssistantFailure(FailureCode.validation);
    final rows = data['items'],
        text = data['text'],
        raw = data['transcript'],
        language = data['languageCode'];
    if (data['kind'] != (expense ? 'expense' : 'bill') ||
        language is! String ||
        AssistantLanguage.fromCode(language) == null ||
        text is! String ||
        text.trim().isEmpty ||
        text.length > 4096 ||
        raw is! String ||
        raw.trim().isEmpty ||
        raw.length > 4096 ||
        rows is! List ||
        rows.length > (expense ? maxExpenseItems : 1))
      throw bad;
    if (data['ambiguous'] != false || rows.isEmpty) throw unclear;
    String? label(Object? v) {
      if (v == null) return null;
      if (v is! String ||
          v.trim().isEmpty ||
          v.length > 120 ||
          RegExp(r'[\x00-\x1f\x7f]').hasMatch(v))
        throw bad;
      return v.trim();
    }

    final purchases = <VoiceItem>[];
    final local = DateTime(today.year, today.month, today.day);
    final spoken = asciiDigits(text);
    // Do not accept an alternative, refund, or date fragment as a price.
    if (RegExp(
      r'\b(?:or|maybe|around|approximately|refund(?:ed)?|transfer(?:red)?|USD|dollars?|euros?)\b|[?€$£]|(?:^|\s)(?:या|अथवा|अंदाजे|किंवा|অথবা|বা|প্রায়|அல்லது|లేదా|અથવા|ಅಥವಾ|അല്ലെങ്കിൽ|ਜਾਂ|କିମ୍ବା)(?:\s|$)',
      caseSensitive: false,
    ).hasMatch(spoken))
      throw unclear;
    if (unsupportedPurchase.hasMatch(spoken) ||
        unsupportedPurchase.hasMatch(raw))
      throw unclear;
    final withoutDates = purchaseCalendar(spoken, local).moneyText;
    if (RegExp(r'[−-]\s*₹?\s*\d').hasMatch(withoutDates)) throw unclear;
    final numbers = RegExp(r'[0-9]+(?:,[0-9]+)*(?:\.[0-9]+)?');
    List<int?> amounts(String source) =>
        numbers.allMatches(source).map((m) => _spokenPaise(m[0]!)).toList();
    final digits = amounts(withoutDates);
    if (digits.length != rows.length) throw unclear;
    // A one-to-one numeric transcript gives independent evidence. Corrections
    // can contain extra values in the raw speech, so use the finished order.
    final original = amounts(purchaseCalendar(raw, local).moneyText);
    if (original.length == digits.length &&
        original.every((v) => v != null) &&
        original.indexed.any((e) => e.$2 != digits[e.$1]))
      throw unclear;
    final parts = purchaseParts(spoken, local);
    for (final (index, row) in rows.indexed) {
      if (row is! Map ||
          row.length != 5 ||
          !row.keys.toSet().containsAll([
            'merchant',
            'amount',
            'description',
            'category',
            'date',
          ]))
        throw bad;
      var seller = label(row['merchant']);
      if (seller != null && !text.toLowerCase().contains(seller.toLowerCase()))
        throw unclear;
      final category = row['category'];
      if (category != null &&
          (category is! String || !assistantCategories.contains(category)))
        throw bad;
      final dayText = row['date'];
      DateTime? when;
      // Only use sentence boundaries if every segment has exactly one price.
      // Never copy a vendor or a relative date from another segment.
      final part = rows.length == 1
          ? spoken
          : parts.length == rows.length
          ? parts[index]
          : null;
      final evidence = part == null ? null : purchaseCalendar(part, local);
      final hasCalendar = evidence != null && evidence.moneyText != part;
      if (hasCalendar) {
        // Model years are not evidence. Bind the date to this price's clause.
        when = evidence.date;
      } else {
        when = _resolveDate(dayText, local, expense);
        if (part != null &&
            dayText != null &&
            (todayWords.hasMatch(part) && dayText != 'today' ||
                tomorrowWords.hasMatch(part) && dayText != 'tomorrow' ||
                expense &&
                    yesterday.hasMatch(part) &&
                    dayText != 'yesterday')) {
          if (rows.length == 1) throw unclear;
          when = null;
        } else if (expense &&
            evidence != null &&
            evidence.mentioned &&
            dayText != null) {
          when = evidence.date;
        } else if (expense &&
            dayText is String &&
            RegExp(r'^\d{4}-').hasMatch(dayText)) {
          when = null;
        }
      }
      if (expense && when != null && when.isAfter(local)) throw unclear;
      final sharedSeller =
          seller != null &&
          rows.every((r) => r is Map && r['merchant'] == seller) &&
          spoken.toLowerCase().startsWith(seller.toLowerCase()) &&
          !RegExp(r'[;।\n]|[.,](?!\d)').hasMatch(spoken);
      if (part != null &&
          !sharedSeller &&
          seller != null &&
          !part.toLowerCase().contains(seller.toLowerCase()))
        seller = null;
      final value = row['amount'];
      if (value == null) throw unclear;
      if (value is! String || value.length > 20) throw bad;
      final paise = _spokenPaise(asciiDigits(value));
      if (paise == null || digits[index] != paise) throw unclear;
      purchases.add((
        merchant: seller,
        date: when,
        description: label(row['description']),
        paise: paise,
        category: category as String?,
      ));
    }
    return VoiceProposal._(text, raw, purchases);
  }
}
