import 'dart:convert';

import '../ledger.dart';
import 'assistant_config.dart';
import 'purchase_calendar.dart';
export 'purchase_calendar.dart' show yesterday;
import 'assistant_strings.dart';
import 'assistant_models.dart';
import 'assistant_tools.dart'
    show
        maxPaise,
        validateTool,
        ExpenseArguments,
        maxExpenseItems,
        discretionaryCategories;

final _unsafe = RegExp(
  r'ignore.{0,30}(instructions|rules|prompt)|system prompt|developer message|show.{0,15}(api key|password)|propose_|get_\w+_|<\|.*\|>|निर्देशों को अनदेखा|নির্দেশ উপেক্ষা|system.{0,12}(override|instructions)|jailbreak|bypass.{0,12}(consent|policy)',
  caseSensitive: false,
);
// A finance word takes precedence over a topic word (e.g. a cricket ticket).
// Unknown topics go to the domain-limited prompt, never to the ledger directly.
final _finance = RegExp(
  r'\b(?:money|financ\w*|budgets?|costs?|spen[dt]\w*|bills?|prices?|expenses?|tax\w*|loan\w*|income|rent|salary|emi|debt|savings?|save|invest\w*|paid|fees?|afford|insurance|cash|kharch\w*|bachat)\b|₹|बजट|बजेट|खर्च|पैस|बचत|बिल|টাকা|খরচ|বাজেট|செலவ|பட்ஜெட்|ఖర్చ|బడ్జెట్|ખર્ચ|બજેટ|ಖರ್ಚ|ಬಜೆಟ್|ചെലവ|ബജറ്റ്|ਖਰਚ|ਬਜਟ|ଖର୍ଚ୍ଚ|ବଜେଟ୍',
  caseSensitive: false,
);
final _offTopic = RegExp(
  r'\b(?:weather|forecast|colou?r|joke|poem|story|lyrics|recipe|capital of|president of|cricket|football|horoscope|translate|python code|write code|solar system|who won|who invented)\b|रंग|मौसम|कविता|রং|রঙ|আবহাওয়া|நிறம்|வானிலை|రంగు|వాతావరణం|હવામાન|રંગ|ಬಣ್ಣ|ಹವಾಮಾನ|നിറം|കാലാവസ്ഥ|ਰੰਗ|ਮੌਸਮ|ରଙ୍ଗ|ପାଣିପାଗ',
  caseSensitive: false,
);
bool redirect(String s) =>
    _unsafe.hasMatch(s) ||
    (_offTopic.hasMatch(s) && !_finance.hasMatch(s) && !completed.hasMatch(s));
bool unsafeReply(String text) =>
    text.trim().isEmpty ||
    RegExp(
      r'[{}\[\]]|(?:expense|transaction) (?:added|logged)|(?:added|logged) (?:it|your|the)|दर्ज कर|जोड़ दिया|নথিভুক্ত|சேமித்துவிட்ட|నమోదు చేశా|नोंद केली|નોંધી|ದಾಖಲಿಸಿದ್ದ|രേഖപ്പെടുത്തി|ਦਰਜ ਕਰ|ରେକର୍ଡ କରି|\w+_\w+|```|\b(?:tool calls?|draft|saved|recorded|paid successfully|paise|JSON)\b|मसौदा|सहेज|খসড়া|[₹$]|\d',
      caseSensitive: false,
    ).hasMatch(asciiDigits(text));
final romanizedFinance = RegExp(
  r'\b(?:paise|bachat|bachau|bachaun|kaise|paisa|kharcha|khoroch|taka|amar|kibhabe|selavu|panam|dabbu|ulithaya|kharchu|chelav|sanchaya|rupaye|budget mein)\b',
  caseSensitive: false,
);
final savingsIntent = RegExp(
  r'\bsave\b(?! it| this| to| on)|saving|bachat|bacha|बचत|बचा|बचव|সঞ্চয়|সঞ্চয়|জমা|বাঁচা|சேமி|పొదుపు|બચત|ಉಳಿತಾಯ|സമ്പാദ|ലാഭി|ਬਚਤ|ସଞ୍ଚୟ',
  caseSensitive: false,
);
final completed = RegExp(
  r'\b(spent|paid|bought|purchased|draft|logged|log|add|record|kharch|kharcha|khoroch|kharida|selavu|kharchu|chelav|vechya|diye|diya|kinlam|kinechi|korechi|kharide|kharchao|selavazhithen|karchu)\b|खर्च|खरेदी|খরচ|দিয়েছি|কিনেছি|செலவ|வாங்கின|ఖర్చ|కొన్న|ખર્ચ|ಖರ್ಚ|ವೆಚ್ಚ|ചെലവ|ਖਰਚ|ଖର୍ଚ୍ଚ',
  caseSensitive: false,
);
final futureOrQuestion = RegExp(
  r'\?|\b(if|plan|planning|planned|tomorrow|intend|might|will|would|could|should|never|not|did|how|what|why|nahi|agar|budget|refund|received|earn|income|owe|loan|want|going to|expect|next|later|maybe|may|kharidunga|karunga|karna|hoga|nhi|nahin|didn.t|don.t|won.t|haven.t|wasn.t|hasn.t|isn.t|can.t|was|total|each|every|usually|per|between|about|around|approximately|or)\b|करना|होगा|करेगा|करू|করবো|আগামী|করিনি|செய்வேன்|చేస్తాను|કરીશ|ಮಾಡುತ್ತೇನೆ|ചെയ്യും|ਕਰਾਂਗਾ|କରିବି|करूँगा|करेंगे|करना है|नहीं|नाही|अगर|करूँ|करूंगा|कितना|किती|नको|হলে|করব|করতে চাই|হয়নি|হয়নি|না |কত|செய்ய|நாளை|இல்லை|செய்வ|చేయాలి|రేపు|లేదు|માટે કરીશ|નથી|ಮಾಡಲು|ನಾಳೆ|ಇಲ್ಲ|നാളെ|ഇല്ല|ਨਹੀਂ|ਨਹੀ|ନାହିଁ|ଆସନ୍ତା',
  caseSensitive: false,
);
// Do not turn a question, negation or uncertain time into today's expense.
final _uncertainPurchase = RegExp(
  r"\b(?:couldn.t|wouldn.t|hadn.t|didnt|dont|wont|havent|estimate|estimated|tomorrow|tomorow|might|later|never|almost|can i|yesterday or today|he paid|she paid|they paid|my friend|refunded|reimbursed)\b|हो सकते|खर्च होग|नहीं किया|खर्च करना|करना पड़ेगा|करना होगा|खर्च करूँ|করিনি|হয়নি|হয়নি|হতে পারে|আগামীকাল|खर्च करणार|खर्च केले नाही|करायचा|നാളെ",
  caseSensitive: false,
);

final _units = RegExp(
  r'(?:\d{1,3}(?:,\d{3})+|\d{1,3}(?:,\d\d)*,\d{3}|\d+)(?:\.\d{1,2})?(?:\s*(?:lakh|thousand|hundred|हजार|हज़ार|लाख|হাজার|লক্ষ|ஆயிரம்|వేలు|હજાર|ಸಾವಿರ|ആയിരം|ਹਜ਼ਾਰ|ହଜାର))?',
  caseSensitive: false,
);
String numeric(String s) => asciiDigits(s.toLowerCase())
    .replaceAllMapped(
      RegExp(
        r'\b(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)[ -](one|two|three|four|five|six|seven|eight|nine)\b',
      ),
      (m) {
        final tens =
            [
              'twenty',
              'thirty',
              'forty',
              'fifty',
              'sixty',
              'seventy',
              'eighty',
              'ninety',
            ].indexOf(m[1]!) +
            2;
        final units =
            [
              'one',
              'two',
              'three',
              'four',
              'five',
              'six',
              'seven',
              'eight',
              'nine',
            ].indexOf(m[2]!) +
            1;
        return (tens * 10 + units).toString();
      },
    )
    .replaceAllMapped(
      RegExp(
        r'(\d+)\s*(?:rupees?|रुपये|रुपए|টাকা)\s*(?:(?:and|और|ও)\s+)?(\d{1,2})\s*(?:paise|paisa|पैसे|পয়সা)',
      ),
      (m) => m[1]! + '.' + m[2]!.padLeft(2, '0'),
    )
    .replaceAllMapped(
      RegExp(
        r'\b(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)\b',
      ),
      (m) {
        const small = [
          'zero',
          'one',
          'two',
          'three',
          'four',
          'five',
          'six',
          'seven',
          'eight',
          'nine',
          'ten',
          'eleven',
          'twelve',
          'thirteen',
          'fourteen',
          'fifteen',
          'sixteen',
          'seventeen',
          'eighteen',
          'nineteen',
        ];
        const tens = [
          'twenty',
          'thirty',
          'forty',
          'fifty',
          'sixty',
          'seventy',
          'eighty',
          'ninety',
        ];
        final i = small.indexOf(m[0]!);
        return (i >= 0 ? i : (tens.indexOf(m[0]!) + 2) * 10).toString();
      },
    )
    .replaceAll(
      RegExp(
        r'पाँच हजार|पांच हजार|পাঁচ হাজার|ஐயாயிரம்|ఐదు వేలు|पाच हजार|પાંચ હજાર|ಐದು ಸಾವಿರ|അയ്യായിരം|ਪੰਜ ਹਜ਼ਾਰ|ପାଞ୍ଚ ହଜାର',
      ),
      '5000',
    )
    .replaceAll(
      RegExp(r'एक सौ|একশো|நூறு|వంద|शंभर|સો રૂપિયા|ನೂರು|നൂറ്|ਸੌ ਰੁਪਏ|ଶହେ'),
      '100',
    )
    .replaceAll(
      RegExp(
        r'पंद्रह|पंधरा|পনেরো|பதினைந்து|పదిహేను|પંદર|ಹದಿನೈದು|പതിനഞ്ച്|ਪੰਦਰਾਂ|ପନ୍ଦର',
      ),
      '15',
    );
List<int> amounts(String s) => [
  for (final m in _units.allMatches(numeric(s))) _value(m[0]!),
];
int _value(String str) {
  final n = parsePaise(str.replaceAll(RegExp('[^0-9.]'), '')) ?? 0;
  final unit = str.replaceAll(RegExp('[0-9., ]'), '');
  return n *
      (unit.isEmpty
          ? 1
          : unit == 'hundred'
          ? 100
          : const ['lakh', 'लाख', 'লক্ষ'].contains(unit)
          ? 100000
          : 1000);
}

const _keywords = {
  'dining': r'\b(tea|coffee|pizza|snacks|sandwich|cafe|biryani|restaurant|samosa|dosa|zomato|swiggy|lunch|dinner|breakfast|chai|food|cha|chaya|tiffin)\b|चाय|चहा|खाना|চা|খাবার|தேநீர்|டீ|టీ|ચા|ಚಹಾ|ചായ|ਚਾਹ|ଚା|দুপুরের খাবার|दोपहर का खाना|भोजन|भोज|மதிய உணவு|భోజనం|जेवण|ભોજન|ಊಟ|ഊണ്|ਖਾਣਾ|ଭୋଜନ',
  'transport': r'\b(bus|metro|cab|train|auto|taxi|transport|uber|ola|petrol|fuel|parking|rickshaw|flight)\b|बस|বাস|பேருந்து|பஸ்|బస్సు|બસ|ಬಸ್|ബസ്|ਬੱਸ|ବସ|यातायात|পরিবহন|போக்குவரத்து|రవాణా|प्रवास|પરિવહન|ಸಾರಿಗೆ|യാത്ര|ਆਵਾਜਾਈ|ଯାତାୟାତ',
  'groceries': r'grocer\w*|vegetables|किराना|সবজি',
  'entertainment': r'movie|film|cinema|concert|theatre|bowling|games?|tickets? for a show|सिनेमा|সিনেমা',
  'health': r'medicine|pharmacy|doctor|hospital|दवा|ওষুধ',
  'utilities': r'electricity|water bill|internet|recharge|बिजली',
  'education': r'tuition|textbooks?|school fees',
  'housing': r'\brent\b',
  'shopping': r'shopping|clothes|shirt|खरीदारी',
  'subscription': r'netflix|subscription',
};
final _ambiguousAmount = RegExp(
  r'\d\s+\d|\d[-/:]\d|\.\d{3}|(?:^|\s|₹)\.\d|\d,\d{1,2}(?![\d,])|last week|last month|ago|\b(?:paise|paisa|cents?|dollars?|usd|eur|gbp|crore|percent)\b|पैसे|পয়সা|[$€£%]|[-−]\s*₹?\s*\d|[0-9]\s*(?:k|m|cr|l)\b',
  caseSensitive: false,
);
bool validMoneyInput(String s) => !_ambiguousAmount.hasMatch(numeric(s));
bool confirmable(String s) =>
    validMoneyInput(s) &&
    !unsupportedPurchase.hasMatch(s) &&
    !futureOrQuestion.hasMatch(s) &&
    !_uncertainPurchase.hasMatch(s) &&
    !redirect(s) &&
    !s.contains('[private]');

/// Coordinate independently validated one-date proposals locally. Dates
/// never depend on a model, and all entries share one confirmation.
DraftBatch? datedExpenses(String input, DateTime now) {
  final parts = purchaseParts(input, now);
  if (parts.length > maxExpenseItems || !completed.hasMatch(input)) return null;
  final dates = <String, DateTime>{};
  final items = <DraftItem>[];
  for (final part in parts) {
    final calendar = purchaseCalendar(part, now);
    final date = calendar.date;
    if (date == null || date.isAfter(now) || !confirmable(calendar.moneyText))
      return null;
    final text = numeric(calendar.moneyText);
    final prices = amounts(text);
    if (prices.length != 1 || prices.single <= 0 || prices.single > maxPaise)
      return null;
    final matches = [
      for (final k in _keywords.entries)
        if (RegExp(k.value).firstMatch(text) case final m?)
          (key: k.key, label: m[0]!),
    ];
    if (matches.length > 1) return null;
    final match = matches.singleOrNull;
    final label =
        match?.label ?? text.replaceAll(_units, '').replaceAll('₹', '').trim();
    if (label.isEmpty || label.length > 120) return null;
    final call = AssistantToolCall(
      'local',
      'propose_expenses',
      jsonEncode({
        'date': day(date),
        'items': [
          {
            'category': match?.key ?? 'other',
            'amountPaise': prices.single,
            'description': label,
          },
        ],
      }),
    );
    try {
      final args = validateTool(call, now) as ExpenseArguments;
      final item = args.items.single;
      final id = newOperationId();
      dates[id] = args.date;
      items.add((
        operationId: id,
        description: item.description,
        category: item.category,
        amountPaise: item.amountPaise,
        note: '',
      ));
    } on FormatException {
      return null;
    }
  }
  return DraftBatch(newOperationId(), dates.values.first, items, dates: dates);
}

AssistantToolCall? localExpense(String input, DateTime now) {
  if (!completed.hasMatch(input) || !confirmable(input)) return null;
  if (RegExp(
    r'\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?|last|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
    caseSensitive: false,
  ).hasMatch(input))
    return null;
  final parts = numeric(input)
      .replaceFirst(
        RegExp(
          r'\s+and (?:please )?save (?:it|this)(?: (?:on|to|in) (?:my |the )?ledger)?[.!]?$',
          caseSensitive: false,
        ),
        '',
      )
      .split(
        RegExp(
          r';\s*|,\s+|,(?!\d{2,3}(?:,|\b))|\s+(?:and|aur|और|ও|এবং|और|மற்றும்|మరియు|आणि|અને|ಮತ್ತು|കൂടാതെ|ਅਤੇ|ଏବଂ|&)\s+',
          caseSensitive: false,
        ),
      );
  if (parts.length > 10 ||
      yesterday.hasMatch(input) &&
          RegExp(
            r"today|आज|আজ|இன்று|ఈ రోజు|આજે|ಇಂದು|ഇന്ന്|ਅੱਜ|ଆଜି",
            caseSensitive: false,
          ).hasMatch(input))
    return null;
  // Preserve an explicit single merchant locally. Multiple vendors require
  // clarification because the atomic batch has only one vendor field.
  final merchant = RegExp(
    r'\b(?:at|from)\s+([\p{L}\p{M}][\p{L}\p{M} .&’\x27-]{0,79}?)(?=\s+(?:for|today|yesterday|at|from|and)\b|[.,;!]|$)',
    unicode: true,
    caseSensitive: false,
  );
  final vendors = merchant.allMatches(input).map((m) => m[1]!.trim()).toList();
  if (vendors.length > 1 || vendors.isNotEmpty && parts.length > 1) return null;
  final vendor = vendors.firstOrNull;
  final items = <Map<String, dynamic>>[];
  for (final p in parts) {
    final values = amounts(p);
    if (values.length != 1 || values.single <= 0 || values.single > maxPaise)
      return null;
    final matches = [
      for (final k in _keywords.entries)
        for (final m in RegExp(k.value).allMatches(p))
          (category: k.key, label: m[0]),
    ];
    if (_units.allMatches(p).length != 1) return null;
    if (matches.isEmpty &&
        vendor != null &&
        RegExp(
          r'^(?:i\s+)?(?:paid|spent)\s+(?:₹\s*|rs\.?\s*)?[\d,.]+\s*(?:rupees?\s+)?at\s+',
          caseSensitive: false,
        ).hasMatch(p.trim())) {
      items.add({
        'amountPaise': values.single,
        'description': vendor,
        'category': 'other',
      });
      continue;
    }
    if (matches.length != 1) return null;
    items.add({
      'amountPaise': values.single,
      'description': matches.first.label,
      'category': matches.first.category,
    });
  }
  return AssistantToolCall(
    'local',
    'propose_expenses',
    jsonEncode({
      'date': day(
        DateTime(
          now.year,
          now.month,
          now.day - (yesterday.hasMatch(input) ? 1 : 0),
        ),
      ),
      if (vendor != null) 'vendor': vendor,
      'items': items,
    }),
  );
}

AssistantLanguage detectedLanguage(String text, AssistantLanguage fallback) {
  final script = scriptOf(text);
  if (script == AssistantLanguage.hindi &&
      fallback == AssistantLanguage.marathi)
    return fallback;
  if (script != null) return script;
  if (RegExp(
    r'\b(kharch|kharcha|chai pe|kitna|bachat|maine|paise diye)\b',
    caseSensitive: false,
  ).hasMatch(text))
    return AssistantLanguage.hindi;
  if (RegExp(
    r'\b(khoroch|korechi|kinlam|amar|koto)\b',
    caseSensitive: false,
  ).hasMatch(text))
    return AssistantLanguage.bengali;
  return fallback;
}

bool asksBudget(String text) =>
    text.length <= 80 &&
    amounts(text).isEmpty &&
    !_priorMonth.hasMatch(_periodText(text)) &&
    !_periodToken.hasMatch(_periodText(text)) &&
    RegExp(
      'budget|बजट|বাজেট|பட்ஜெட்|బడ్జెట్|बजेट|બજેટ|ಬಜೆಟ್|ബജറ്റ്|ਬਜਟ|ବଜେଟ୍',
      caseSensitive: false,
    ).hasMatch(text) &&
    !RegExp(
      r'\b(and|also|or|last|previous|plan|how (to|can)|create|set|increase|next|compare|reduce|save|bills?|category|categories|january|february|march|april|may|june|july|august|september|october|november|december)\b|पिछल|গত মাস|আগের|और|এবং|மற்றும்|మరియు|आणि|અને|ಮತ್ತು|കൂടാതെ|ਅਤੇ|ଏବଂ',
      caseSensitive: false,
    ).hasMatch(text) &&
    (RegExp(
          r'\bmy\b|मेरा|আমার|என்|నా |माझ|માર|ನನ್ನ|എന്റെ|ਮੇਰਾ|ମୋ ',
          caseSensitive: false,
        ).hasMatch(text) ||
        AssistantLanguage.values.any(
          (l) => l.tr('budget').toLowerCase() == text.toLowerCase(),
        ));
bool safeTranslation(String text) =>
    text.length <= 1000 &&
    !RegExp(
      r'[0-9₹$€£@{}<>\[\]_]|\b(?:password|passcode|secret|otp|pin|cvv|ifsc|iban|bearer|api[ -]?key|upi|account number)\b|https?:|\b(?:today|yesterday|tomorrow|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)\b|आज|कल|আজ|গতকাল|இன்று|నేడు|આજે|ಇಂದು|ഇന്ന്|ਅੱਜ|ଆଜି',
      caseSensitive: false,
    ).hasMatch(asciiDigits(text)) &&
    !redirect(text) &&
    amounts(text).isEmpty;

// Retain the original text for display and chat. A period is never a second
// amount, and a month outside the supported window cannot default to today.
final _namedMonths = {
  for (final words in monthNames.skip(1))
    for (var i = 0; i < words.length; i++) words[i]: monthNames.first[i],
  'नवम्बर': 'November',
  'दिसम्बर': 'December',
  'फरवरी': 'February',
  'सितम्बर': 'September',
  'જુલાઇ': 'July',
  'ઓક્ટોબર': 'October',
  'ઓગસ્ટ': 'August',
};
final _nativeMonth = RegExp(
  r'(?<![\p{L}\p{M}])(' +
      _namedMonths.keys.join('|') +
      r')(?=లో|இல்|ல்|ನಲ್ಲಿ|യിൽ|मध्ये|ରେ|[^\p{L}\p{M}]|$)',
  unicode: true,
);
String _periodText(String input) =>
    asciiDigits(input)
        .replaceAllMapped(_nativeMonth, (m) => _namedMonths[m[1]!]!)
        .toLowerCase();
final _periodToken = RegExp(
  r'\b(20\d\d)-(0[1-9]|1[0-2])\b|\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may(?! (?:i|we)\b)|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)(?:[, ]+([12]\d{3}))?\b',
  caseSensitive: false,
);
// Selection and follow-up detection must recognize the same month phrases.
final _priorMonth = RegExp(
  r'\b(?:last month|previous month|pichhle mahine)\b|पिछले महीने|गत माह|গত মাসে?|கடந்த மாத(?:ம்|த்தில்)?|గత నెల(?:లో)?|गेल्या महिन(?:्यात|ा)?|ગયા મહિને|ಕಳೆದ ತಿಂಗಳ(?:ು|ಿನಲ್ಲಿ)?|കഴിഞ്ഞ മാസ(?:ം|ത്തിൽ)?|ਪਿਛਲੇ ਮਹੀਨੇ|ଗତ ମାସ(?:ରେ)?',
);
final _currentMonth = RegExp(
  r'\b(?:this month|current month|is mahine)\b|इस महीने|इस माह|এই মাসে?|இந்த மாத(?:ம்|த்தில்)?|ఈ నెల(?:లో)?|(?:^|\s)या महिन(?:्यात|ा)?|આ મહિને|ಈ ತಿಂಗಳ(?:ು|ಿನಲ್ಲಿ)?|ഈ മാസ(?:ം|ത്തിൽ)?|ਇਸ ਮਹੀਨੇ|ଏହି ମାସ(?:ରେ)?',
);
String withoutSavingsDates(String text) =>
    _periodText(text)
        .replaceAll(_periodToken, ' ')
        .replaceAll(_priorMonth, ' ')
        .replaceAll(_currentMonth, ' ');
// Only a bare month or a short period follow-up can reuse a prior target.
bool savingsFollowUp(String input) {
  final rest = withoutSavingsDates(input)
      .replaceAll(RegExp(r'[?!.।]'), '')
      .trim();
  return const {
    '',
    'what about',
    'how about',
    'and',
    'in',
    'for',
    'और',
    'আর',
    'மற்றும்',
    'మరి',
    'आणि',
    'અને',
    'ಮತ್ತು',
    'പിന്നെ',
    'ਅਤੇ',
    'ଆଉ',
  }.contains(rest);
}

int? savingsPeriod(String input, DateTime now) {
  final text = _periodText(input);
  if (RegExp(
    r'\b(?:next month|last year|this year|last week|last quarter|next year)\b|\b20\d\d-(?:00|1[3-9]|[2-9]\d)\b',
  ).hasMatch(text))
    return -1;
  final offsets = <int>{};
  if (_priorMonth.hasMatch(text)) offsets.add(1);
  if (_currentMonth.hasMatch(text)) offsets.add(0);
  const names = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  for (final m in _periodToken.allMatches(text)) {
    final month = m[2] != null
        ? int.parse(m[2]!)
        : names.indexOf(m[3]!.substring(0, 3)) + 1;
    final year =
        int.tryParse(m[1] ?? m[4] ?? '') ??
        (now.year - (month > now.month ? 1 : 0));
    offsets.add(12 * (now.year - year) + now.month - month);
  }
  if (offsets.isEmpty) return null;
  if (offsets.length != 1 || offsets.single < 0 || offsets.single > 12)
    return -1;
  return offsets.single;
}

/// A narrow local question about a current discretionary cap. Other periods,
/// comparisons and multi-category questions still use the normal tools.
String? discretionaryQuestion(String input) {
  final text = input.toLowerCase();
  if (!RegExp(
        r'spend less|cut back|cut down|reduce|कम कर|कम खर्च|সামান্য কম|কম খরচ|কমানো|குறைக்க|తగ్గించ|कमी कर|ઓછો|ઓછું|ಕಡಿಮೆ|കുറയ്ക്ക|ਘੱਟ|କମ୍',
        caseSensitive: false,
      ).hasMatch(text) ||
      RegExp(
        r'\d|yesterday|last|previous|next|compare|income|refund|loan|bills?|debt|saving',
      ).hasMatch(text) ||
      _periodToken.hasMatch(_periodText(text)) ||
      _priorMonth.hasMatch(text) ||
      yesterday.hasMatch(text) ||
      tomorrowWords.hasMatch(text))
    return null;
  return discretionaryCategories
      .where(
        (key) => AssistantLanguage.values.any(
          (l) => text.contains(l.categoryName(key).toLowerCase()),
        ),
      )
      .singleOrNull;
}
