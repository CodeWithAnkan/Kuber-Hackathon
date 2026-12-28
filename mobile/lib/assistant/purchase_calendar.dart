import 'assistant_strings.dart';

/// Remove calendar spans *before* extracting prices. A present but unresolved
/// date requires review. Never replace it with today's date.
typedef CalendarText = ({String moneyText, bool mentioned, DateTime? date});

final _months = <String, int>{
  for (final names in monthNames)
    for (final (i, name) in names.indexed) name.toLowerCase(): i + 1,
  for (final (i, name) in monthNames.first.indexed)
    name.substring(0, 3).toLowerCase(): i + 1,
  'sept': 9,
  'फरवरी': 2,
  'नवम्बर': 11,
  'दिसम्बर': 12,
  'सितम्बर': 9,
  'নভেম্বর': 11,
  'নভেম্বরে': 11,
  'ਨਵੰਬਰ': 11,
  'നവംബര്‍': 11,
  'નવેમ્બર': 11,
  'ನವೆಂಬರ್': 11,
};
final _names =
    (_months.keys.toList()..sort((a, b) => b.length.compareTo(a.length)))
        .map(RegExp.escape)
        .join('|');
const _ordinal =
    r'(?:st|nd|rd|th|वीं|वा|रा|री|রা|লা|ঠা|ই|শে|ஆம்|ம்|వ|ನೇ|ന്|મી|મો|ତାରିଖ)?';
final _calendar = RegExp(
  r'(?<![\d₹.])(?:(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})|'
          r'(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})|'
          r'(\d{1,2})/(\d{1,2})|'
          r'(\d{1,2})' +
      _ordinal +
      r'\s*(?:of\s+)?(' +
      _names +
      r')(?![a-z])|'
          r'(?<![a-z])(' +
      _names +
      r')\s+(\d{1,2})' +
      _ordinal +
      r')'
          r'(?!\d)(?:,?\s+((?:19|20|21)\d\d)(?!\d))?',
  caseSensitive: false,
);
final _weekdays = [
  'monday|सोमवार|সোমবার|திங்கள்|సోమవారం|સોમવાર|ಸೋಮವಾರ|തിങ്കൾ|ਸੋਮਵਾਰ|ସୋମବାର',
  'tuesday|मंगलवार|मंगळवार|মঙ্গলবার|செவ்வாய்|మంగళవారం|મંગળવાર|ಮಂಗಳವಾರ|ചൊവ്വ|ਮੰਗਲਵਾਰ|ମଙ୍ଗଳବାର',
  'wednesday|बुधवार|বুধবার|புதன்|బుధవారం|બુધવાર|ಬುಧವಾರ|ബുധൻ|ਬੁੱਧਵਾਰ|ବୁଧବାର',
  'thursday|गुरुवार|बृहस्पतिवार|বৃহস্পতিবার|வியாழன்|గురువారం|ગુરુવાર|ಗುರುವಾರ|വ്യാഴം|ਵੀਰਵਾਰ|ଗୁରୁବାର',
  'friday|शुक्रवार|শুক্রবার|வெள்ளி|శుక్రవారం|શુક્રવાર|ಶುಕ್ರವಾರ|വെള്ളി|ਸ਼ੁੱਕਰਵਾਰ|ଶୁକ୍ରବାର',
  'saturday|शनिवार|শনিবার|சனி|శనివారం|શનિવાર|ಶನಿವಾರ|ശനി|ਸ਼ਨੀਵਾਰ|ଶନିବାର',
  'sunday|रविवार|রবিবার|ஞாயிறு|ఆదివారం|રવિવાર|ಭಾನುವಾರ|ഞായർ|ਐਤਵਾਰ|ରବିବାର',
].map((s) => RegExp('(?:' + s + ')', caseSensitive: false)).toList();
final todayWords = RegExp(
  r'\btoday\b|आज|আজ|இன்று|ఈరోజు|ఈ రోజు|నేడు|આજે|ಇಂದು|ഇന്ന്|ਅੱਜ|ଆଜି',
  caseSensitive: false,
);
final yesterday = RegExp(
  r'\byesterday\b|(?:^|\s)कल(?=\s|$|[,।.])|গতকাল|நேற்று|నిన్న|काल|ગઈકાલ|ನಿನ್ನೆ|ഇന്നലെ|ਕੱਲ੍ਹ|ଗତକାଲି|\bkal\b',
  caseSensitive: false,
);
final tomorrowWords = RegExp(
  r'\btomorrow\b|আগামীকাল|நாளை|రేపు|उद्या|આવતીકાલ|ನಾಳೆ|നാളെ|ଆସନ୍ତାକାଲି',
  caseSensitive: false,
);
final _correction = RegExp(
  r'\b(?:sorry|i mean|correction|make that|actually)\b|माफ़ करें|माफ करना|सॉरी|ভুল বলেছি|மன்னிக்கவும்|క్షమించండి|માફ કરશો|ಕ್ಷಮಿಸಿ|ക്ഷമിക്കണം|ਮਾਫ਼|କ୍ଷମା',
  caseSensitive: false,
);
final _monthAndYear = RegExp(
  '(?:' + _names + r')\s+(?:19|20|21)\d\d\b',
  caseSensitive: false,
);
const _ordinalNames = [
  'first',
  'second',
  'third',
  'fourth',
  'fifth',
  'sixth',
  'seventh',
  'eighth',
  'ninth',
  'tenth',
  'eleventh',
  'twelfth',
  'thirteenth',
  'fourteenth',
  'fifteenth',
  'sixteenth',
  'seventeenth',
  'eighteenth',
  'nineteenth',
  'twentieth',
  'twenty first',
  'twenty second',
  'twenty third',
  'twenty fourth',
  'twenty fifth',
  'twenty sixth',
  'twenty seventh',
  'twenty eighth',
  'twenty ninth',
  'thirtieth',
  'thirty first',
];
final _ordinals = RegExp(
  r'\b(' +
      _ordinalNames.join('|').replaceAll(' ', r'[- ]') +
      r')\s+(?:of\s+)?(?=' +
      _names +
      r')',
  caseSensitive: false,
);
final _unpaired = RegExp(
  r'\b\d{1,2}(?:st|nd|rd|th)\b|\b(?:on|dated|date|year|in)\s+\d{1,4}\b(?![.,]\d)',
  caseSensitive: false,
);
CalendarText purchaseCalendar(String input, DateTime now) {
  final local = DateTime(now.year, now.month, now.day);
  final dates = <DateTime?>[];
  final text = asciiDigits(input).replaceAllMapped(_ordinals, (m) {
    final n = _ordinalNames.indexOf(m[1]!.toLowerCase().replaceAll('-', ' '));
    return (n + 1).toString() + ' ';
  });
  final cleaned = text.replaceAllMapped(_calendar, (m) {
    int? n(int i) => int.tryParse(m[i] ?? '');
    final month =
        n(2) ?? n(5) ?? n(8) ?? _months[(m[10] ?? m[11])?.toLowerCase()]!;
    final d = n(3) ?? n(4) ?? n(7) ?? n(9) ?? n(12)!;
    final year = n(1) ?? n(6) ?? n(13);
    final value = DateTime(year ?? local.year, month, d);
    final ambiguous = (m[4] != null || m[7] != null) && d <= 12 && d != month;
    dates.add(
      ambiguous ||
              value.month != month ||
              value.day != d ||
              value.year < 1900 ||
              value.year > 2100 ||
              year == null && value.isAfter(local)
          ? null
          : value,
    );
    return ' ';
  });
  if (_unpaired.hasMatch(cleaned) || _monthAndYear.hasMatch(cleaned))
    dates.add(null);
  DateTime relative(int diff) =>
      DateTime(local.year, local.month, local.day + diff);
  if (todayWords.hasMatch(cleaned)) dates.add(local);
  if (tomorrowWords.hasMatch(cleaned)) dates.add(relative(1));
  if (yesterday.hasMatch(cleaned) && !tomorrowWords.hasMatch(cleaned))
    dates.add(relative(-1));
  for (final (i, re) in _weekdays.indexed) {
    if (!re.hasMatch(cleaned)) continue;
    final diff = (local.weekday - i - 1) % 7;
    final last = RegExp(
      r'\blast\b|पिछले|गेल्या|গত |கடந்த|గత |ગયા|ಕಳೆದ|കഴിഞ്ഞ|ਪਿਛਲੇ|ଗତ ',
      caseSensitive: false,
    ).hasMatch(cleaned);
    final next = RegExp(
      r'\bnext\b|अगले|আগামী|அடுத்த|వచ్చే|આવતા|ಮುಂದಿನ|അടുത്ത|ਅਗਲੇ|ଆସନ୍ତା',
      caseSensitive: false,
    ).hasMatch(cleaned);
    dates.add(
      next
          ? relative(7 - diff)
          : diff > 0
          ? relative(-diff)
          : last
          ? relative(-7)
          : null,
    );
  }
  final matches = dates.toSet();
  return (
    moneyText: cleaned
        .replaceAll(_unpaired, ' ')
        .replaceAll(_monthAndYear, ' '),
    mentioned: dates.isNotEmpty,
    date: matches.length == 1
        ? matches.single
        : dates.isNotEmpty && _correction.hasMatch(text)
        ? dates.last
        : null,
  );
}

final unsupportedPurchase = RegExp(
  r'\b(?:refund(?:ed)?|transfer(?:red)?|reimbursed|cashback|deposited|salary|income|credited|received|USD|EUR|GBP|dollars?|euros?)\b|रिफंड|रिफ़ंड|ट्रांसफर|फेरत|ফেরত|রিফান্ড|திரும்பப் பெற்ற|రిఫండ్|પરત મળ્યા|ಮರುಪಾವತಿ|റീഫണ്ട്|ਰਿਫੰਡ|ରିଫଣ୍ଡ',
  caseSensitive: false,
);
final _separator = RegExp(
  r'[;।\n!?]|[.,](?!\d)|\s+(?:and|aur|और|ও|এবং|আর|மற்றும்|మరియు|आणि|અને|ಮತ್ತು|കൂടാതെ|ਅਤੇ|ଏବଂ|&)\s+',
  caseSensitive: false,
);

/// Split only between purchases. Conjunctions in "movies and outings"
/// or before "and spent" stay with the same price.
List<String> purchaseParts(String input, DateTime now) {
  final parts = <String>[];
  var start = 0;
  for (final split in _separator.allMatches(input)) {
    final left = input.substring(start, split.start);
    final right = input.substring(split.end);
    if (!RegExp(r'\d').hasMatch(purchaseCalendar(left, now).moneyText) ||
        !RegExp(r'\d').hasMatch(purchaseCalendar(right, now).moneyText))
      continue;
    // A comma before an explicit year belongs to the date.
    if (RegExp(r'^\s*(?:19|20|21)\d\d\b').hasMatch(right) && split[0] == ',')
      continue;
    parts.add(left.trim());
    start = split.end;
  }
  parts.add(input.substring(start).trim());
  return parts;
}
