import 'dart:async';
import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart';
import '../capture.dart' show BillEditor;
import 'assistant_config.dart';
import 'assistant_controller.dart' show previewText;
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_tools.dart';
import 'assistant_transport.dart';
import 'insights.dart';
import 'ai_theme.dart';
import 'ai_motion.dart';
import 'savings_challenge.dart';
import 'deep_analysis.dart';

import 'member_words.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    super.key,
    required this.ledger,
    required this.language,
    required this.transport,
    required this.excluded,
    this.canOpenChat = false,
    this.analysis = false,
    this.onChat,
    this.now = DateTime.now,
  });
  final Ledger ledger;
  final AssistantLanguage language;
  final AssistantTransport transport;
  final Set<String> excluded;
  final bool canOpenChat, analysis;
  final ValueChanged<String>? onChat;
  final DateTime Function() now;
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen>
    with WidgetsBindingObserver {
  AssistantLanguage get l => widget.language;
  final question = TextEditingController(),
      followUp = TextEditingController(),
      months = TextEditingController(),
      price = TextEditingController(),
      reserve = TextEditingController(),
      target = TextEditingController();
  late InsightTopic topic = widget.analysis
      ? InsightTopic.savings
      : InsightTopic.budget;
  AiService get service =>
      widget.analysis ? AiService.analysis : AiService.prism;
  final scroll = ScrollController();
  void toTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  String category = 'dining';
  bool busy = false;
  FinancialSnapshot? snapshot;
  DeepAnalysisReview? deep;
  SavingsEvidence? missing;
  String rangeLabel(TrendRange r) =>
      l.date(day(r.start)) + ' – ' + l.date(day(r.end));
  bool specialist = false;
  Assessment? result;
  final replies = <DiscussionTurn>[];
  String? error;
  bool questionError = false;
  bool showFieldErrors = false;
  int? get duration {
    final text = asciiDigits(months.text.trim());
    if (!RegExp(r'^[0-9]+$').hasMatch(text)) return null;
    final count = int.tryParse(text, radix: 10);
    return count != null && count > 0 ? count : null;
  }

  int? get monthly =>
      monthlyGoal(parsePaise(asciiDigits(target.text)), duration);
  int? get reserved => reserve.text.trim().isEmpty
      ? 0
      : parsePaise(asciiDigits(reserve.text), allowZero: true);

  void clearErrors() {
    error = null;
    questionError = false;
    missing = null;
    showFieldErrors = false;
  }

  void selectTopic(InsightTopic choice) {
    topic = choice;
    clearErrors();
  }

  int generation = 0;
  Timer? expiry;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void reset() {
    expiry?.cancel();
    generation++;
    if (busy) widget.transport.cancel();
    busy = false;
    snapshot = null;
    deep = null;
    specialist = false;
    result = null;
    followUp.clear();
    replies.clear();
    clearErrors();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) setState(reset);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    reset();
    scroll.dispose();
    question.dispose();
    followUp.dispose();
    months.dispose();
    price.dispose();
    reserve.dispose();
    target.dispose();
    super.dispose();
  }

  Future<void> run(
    Future<void> Function(int) work, {
    bool asking = false,
  }) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final token = ++generation;
    setState(() {
      busy = true;
      error = null;
      questionError = asking;
      missing = null;
      showFieldErrors = false;
    });
    try {
      await work(token);
    } on AssistantFailure catch (failure) {
      if (token == generation)
        error = l.tr(switch (failure.code) {
          FailureCode.timeout => 'timeout',
          FailureCode.quotaExhausted => 'quota',
          FailureCode.rateLimited => 'busy',
          FailureCode.upstreamBadResponse when result != null =>
            'assessmentFailed',
          FailureCode.offline => 'offline',
          FailureCode.validation when asking => 'questionFailed',
          FailureCode.validation => 'assessmentFailed',
          _ => 'error',
        });
    } catch (_) {
      if (token == generation) error = l.tr('error');
    } finally {
      if (token == generation) {
        setState(() => busy = false);
        if (error == null &&
            !showFieldErrors &&
            snapshot != null &&
            replies.isEmpty)
          toTop();
        if ((missing != null || replies.isNotEmpty) && error == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && scroll.hasClients)
              scroll.jumpTo(scroll.position.maxScrollExtent);
          });
        }
      }
    }
  }

  Future<void> askQuestion(int token) async {
    final masked = previewText(question.text);
    final choice = await widget.transport.intent(masked, l.code);
    if (token != generation) return;
    if (choice == null) {
      error = l.tr('questionFailed');
      return;
    }
    question.text = masked;
    selectTopic(choice);
    toTop();
  }

  Future<void> preview(int token) async {
    int? cost, keep, goal;
    if (topic == InsightTopic.purchase) {
      cost = parsePaise(asciiDigits(price.text));
      keep = reserved;
      showFieldErrors = cost == null || keep == null;
    } else if (topic == InsightTopic.savings) {
      goal = monthly;
      showFieldErrors = goal == null;
    }
    if (showFieldErrors) return;
    final asOf = widget.now();
    List<TrendRange> gaps = [];
    final s = await FinancialSnapshot.read(
      widget.ledger,
      topic,
      asOf,
      category: category,
      excluded: widget.excluded,
      price: cost,
      reserve: keep,
      onMissing: (values) => gaps = values,
      target: goal,
    );
    if (generation != token) return;
    if (s == null) {
      if (gaps.isNotEmpty) {
        error = [
          l.tr('none'),
          for (final partial in [false, true])
            l.tr(partial ? 'partial' : 'actual') +
                ' · ' +
                FinancialSnapshot.periods(
                  asOf,
                  partial,
                ).where(gaps.contains).map(rangeLabel).join(', '),
        ].join('\n');
        return;
      }
      error = l.tr(switch (topic) {
        InsightTopic.category => 'missingLimit',
        InsightTopic.bills => 'noBills',
        InsightTopic.budget || InsightTopic.purchase => 'unset',
        _ => 'insufficient',
      });
      return;
    }
    snapshot = s;
    expiry = Timer(FinancialSnapshot.lifetime, expireReview);
  }

  Future<void> reviewSavings(int token) async {
    if (monthly == null) {
      showFieldErrors = true;
      return;
    }
    SavingsEvidence? evidence;
    final data = await DeepAnalysisReview.read(
      widget.ledger,
      widget.now(),
      targetPaise: parsePaise(asciiDigits(target.text))!,
      months: duration!,
      onMissing: (value) => evidence = value,
      excluded: widget.excluded,
    );
    if (token != generation) return;
    if (data == null) {
      missing = evidence;
      if (evidence == null) error = l.tr('stale');
      return;
    }
    deep = data;
    expiry = Timer(FinancialSnapshot.lifetime, expireReview);
  }

  Future<void> analyse(int token) async {
    final data = deep!;
    final current = await data.current(widget.ledger, widget.now());
    if (token != generation) return;
    if (!current) {
      expireReview();
      return;
    }
    final rows = await widget.transport.analyseSavings(data);
    if (token != generation) return;
    final checked = await data.validate(widget.ledger, widget.now, rows);
    if (token != generation) return;
    if (checked == null) {
      expireReview();
      return;
    }
    if (checked.plans.any(
      (p) => p.potentialReductionPaise > 9007199254740991 ~/ duration!,
    )) {
      error = l.tr('invalidMonths');
      return;
    }
    expiry?.cancel();
    snapshot = checked;
    specialist = true;
    deep = null;
    expiry = Timer(FinancialSnapshot.lifetime, expireReview);
  }

  void expireReview() => setState(() {
    reset();
    error = l.tr('stale');
  });

  Future<bool> fresh(int token, FinancialSnapshot s) async {
    final valid = await s.current(widget.ledger, widget.now());
    if (token != generation) return false;
    if (!valid) expireReview();
    return valid;
  }

  Future<void> share(int token) async {
    final s = snapshot!;
    if (!await fresh(token, s)) return;
    if (token != generation) return;
    if (result == null) {
      final assessment = await widget.transport.assess(s, language: l.code);
      if (await fresh(token, s) && identical(s, assessment.snapshot))
        result = assessment;
    } else {
      final prompt = replies.isEmpty ? null : previewText(followUp.text);
      final message = await widget.transport.discuss(
        result!,
        l.code,
        question: prompt,
        history: replies,
      );
      if (await fresh(token, s)) {
        replies.add((question: prompt, text: message));
        followUp.clear();
      }
    }
  }

  String label(InsightTopic t) => l.tr(switch (t) {
    InsightTopic.compare => 'trend',
    InsightTopic.savings => 'save',
    _ => t.name,
  });
  String option(int i) => l.tr('option', l.digits('$i'));

  String? amountError(TextEditingController field) {
    if (!showFieldErrors) return null;
    if (field == reserve)
      return reserved == null ? l.tr('invalidReserve') : null;
    return parsePaise(asciiDigits(field.text)) == null
        ? l.tr('positive')
        : null;
  }

  Widget amountField(
    TextEditingController c,
    String name, {
    bool optional = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(l.tr(name) + (optional ? ' · ' + l.tr('optional') : '')),
      Semantics(
        label: l.tr(name),
        child: TextField(
          controller: c,
          style: name == 'goalTotal' ? aiTitle : null,
          enabled: !busy,
          onChanged: (_) => setState(() => error = null),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            prefixIcon: Icon(
              Icons.currency_rupee,
              color: service.end,
              size: 20,
            ),
            hintText: optional ? l.digits('0') : l.tr('value'),
            errorMaxLines: 5,
            errorText: amountError(c),
          ),
        ),
      ),
    ],
  );
  Widget row(String key, int value, {bool delta = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Text(key),
        Text((delta && value > 0 ? '+' : '') + l.amount(value), style: aiLabel),
      ],
    ),
  );
  List<Widget> facts(FinancialSnapshot s) {
    final now = s.created;
    final last = day(DateTime(now.year, now.month - 1));

    final historical =
        topic == InsightTopic.compare || topic == InsightTopic.savings;
    final labels = {
      'budgetPaise': l.tr('budget'),
      'spentPaise': topic == InsightTopic.compare
          ? rangeLabel(s.ranges.first)
          : historical
          ? l.monthLabel(last)
          : l.tr('spent'),
      'previousPaise': rangeLabel(s.ranges.last),
      'targetPaise': l.tr('goal'),
      'outstandingPaise': l.tr('bills'),
      'overduePaise': l.tr('late'),
      'soonPaise': l.tr('soon'),
      'monthlyPaise': l.tr('repeat') + ' · ' + l.tr('month'),
      'annualPaise': l.tr('repeat') + ' · ' + l.tr('year'),
      'pricePaise': l.tr('purchase'),
      'reservePaise': l.tr('reserve'),
      'firstPaise': option(1) + ' · ' + l.tr('cut'),
      'secondPaise': option(2) + ' · ' + l.tr('cut'),
    };
    final categories = {...s.spending.keys, ...s.previous.keys}.toList();
    int change(String key) => (s.spending[key] ?? 0) - (s.previous[key] ?? 0);
    categories.sort((a, b) => change(b).compareTo(change(a)));
    return [
      Text(
        label(topic) +
            (s.category == null ? '' : ' · ' + l.categoryName(s.category!)),
        style: heading,
      ),
      Text(
        (historical && !s.monthToDate
                ? l.tr('actual')
                : topic == InsightTopic.bills
                ? l.tr('date')
                : l.tr('partial')) +
            ' · ' +
            l.date(day(now)),
        style: caption,
      ),
      aiGap,
      for (final e in s.amounts.entries) ...[
        row(labels[e.key]!, e.value),
        if (e.key == 'spentPaise' && s.amounts['budgetPaise'] != null)
          AiMeter(
            e.value,
            s.amounts['budgetPaise']!,
            color: e.value > s.amounts['budgetPaise']! ? Colors.orange : null,
          ),
        if (topic == InsightTopic.compare)
          AiMeter(e.value, s.amounts.values.reduce(max)),
        if (e.key == 'soonPaise' || e.key == 'overduePaise')
          AiMeter(e.value, s.amounts['outstandingPaise']!),
        if (e.key == 'firstPaise' || e.key == 'secondPaise')
          AiMeter(
            e.value,
            s.amounts['targetPaise']!,
            color: e.key == 'secondPaise' ? service.end : service.accent,
          ),
      ],
      if (s.amounts.containsKey('budgetPaise') &&
          (result == null || topic == InsightTopic.purchase))
        row(l.tr('left'), s.available),
      if (topic == InsightTopic.purchase && result == null)
        row(l.tr('gap'), max(0, s.amounts['pricePaise']! - s.available)),
      if (topic == InsightTopic.category || topic == InsightTopic.budget)
        Text(l.tr('used', l.digits(s.usedPercent)), style: caption),
      if (topic == InsightTopic.purchase) Text(l.tr('budgetOnly')),
      if (topic == InsightTopic.savings) Text(l.tr('idea')),
      if (categories.isNotEmpty) ...[
        const Divider(),
        Text(l.tr('category'), style: heading),
        if (topic == InsightTopic.compare)
          row(
            l.tr('change'),
            s.amounts['spentPaise']! - s.amounts['previousPaise']!,
            delta: true,
          ),
        for (final key in categories) ...[
          row(
            l.categoryName(key) +
                (topic == InsightTopic.compare
                    ? ' · ' + l.amount(s.spending[key] ?? 0)
                    : ''),
            change(key),
            delta: topic == InsightTopic.compare,
          ),
          if (topic == InsightTopic.budget)
            AiMeter(s.spending[key]!, s.amounts['spentPaise']!),
        ],
      ],
    ];
  }

  Widget comparison(FinancialSnapshot s, int i) {
    final plan = s.plans[i];
    final color = i == 0 ? service.accent : service.end;
    final projected =
        plan.potentialReductionPaise * (specialist ? duration! : 1);
    final goal = specialist
        ? parsePaise(asciiDigits(target.text))!
        : s.amounts['targetPaise']!;
    return Reveal(
      order: i + 1,
      AiCard(
        tint: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(option(i + 1), style: heading),
                AiBadge(l.member('projected'), color: color),
              ],
            ),
            aiGap,
            Text(l.tr('month') + ' · ' + l.tr('cut'), style: caption),
            for (final c in plan.cuts)
              row(l.categoryName(c.category), -c.proposedReductionPaise),
            row(l.tr('project'), plan.projectedSpendPaise),
            if (specialist)
              row(l.tr('gap') + ' · ' + l.tr('month'), plan.shortfallPaise),
            const Divider(height: 24),
            row(
              l.member('projected') +
                  (specialist
                      ? ' · ' + l.digits(duration.toString()) + ' ×'
                      : ''),
              projected,
            ),
            AiMeter(projected, goal, color: color),
            row(l.tr(specialist ? 'goalTotal' : 'goal'), goal),
            row(
              l.tr(projected > goal ? 'surplus' : 'gap'),
              (goal - projected).abs(),
            ),
          ],
        ),
      ),
    );
  }

  String action(InsightAction a) => switch (a) {
    InsightAction.first => option(1),
    InsightAction.second => option(2),
    InsightAction.due => l.tr('reviewLabel') + ' · ' + l.tr('due'),
    InsightAction.wait => l.tr('postpone'),
    InsightAction.review => l.tr('reviewLabel') + ' · ' + label(topic),
    InsightAction.recurring => l.tr('reviewLabel') + ' · ' + l.tr('repeat'),
    _ => l.tr(a.name),
  };

  Widget goalInputs() => AiCard(
    tint: widget.analysis ? service.accent : null,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.analysis) ...[
          Text(l.tr('${topic.name}Q'), style: aiLabel),
          const SizedBox(height: 8),
        ],
        if (topic == InsightTopic.budget ||
            topic == InsightTopic.compare ||
            topic == InsightTopic.bills)
          Text(
            topic == InsightTopic.compare
                ? l.tr('change')
                : l.date(day(widget.now())),
            style: caption,
          ),
        if (topic == InsightTopic.category)
          DropdownButton<String>(
            value: category,
            itemHeight: null,
            isExpanded: true,
            items: [
              for (final key in assistantCategories)
                DropdownMenuItem(value: key, child: Text(l.categoryName(key))),
            ],
            onChanged: busy
                ? null
                : (v) => setState(() {
                    category = v!;
                    error = null;
                  }),
          ),
        if (topic == InsightTopic.purchase) ...[
          amountField(price, 'purchase'),
          const SizedBox(height: 14),
          amountField(reserve, 'reserve', optional: true),
        ],
        if (topic == InsightTopic.savings) ...[
          amountField(target, 'goalTotal'),
          aiGap,
          Text(l.tr('monthsCount'), style: caption),
          Wrap(
            spacing: 8,
            children: [
              for (final n in [3, 6, 12])
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(l.digits(n.toString())),
                  selected: duration == n,
                  onSelected: busy
                      ? null
                      : (_) => setState(() {
                          months.text = l.digits(n.toString());
                          error = null;
                        }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: months,
            enabled: !busy,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: l.tr('monthsCount'),
              errorMaxLines: 5,
              errorText: showFieldErrors && duration == null
                  ? l.tr('invalidMonths')
                  : null,
            ),
            onChanged: (_) => setState(() => error = null),
          ),
          if (monthly case final n?) row(l.tr('goal'), n),
        ],
      ],
    ),
  );

  Widget evidenceCard(SavingsEvidence e) => AiCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.monthLabel(day(e.month)), style: heading),
        Text(l.tr('entries') + ' · ' + l.digits(e.count.toString())),
        row(l.tr('flexible'), e.total),
        if (e.minimum case final need?) ...[
          Text(e.categories.map(l.categoryName).join(' · ')),
          Text(l.tr('eligibleHelp')),
          aiGap,
          Text(
            l.tr(
              'extraSpend',
              l.amount(need.$2) + ' (' + l.categoryName(need.$1) + ')',
            ),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(l.tr('add')),
            onPressed: busy
                ? null
                : () async {
                    final saved = await Navigator.push(
                      context,
                      aiRoute<DateTime>(
                        BillEditor(
                          ledger: widget.ledger,
                          expense: true,
                          spentOn: e.month,
                        ),
                      ),
                    );
                    if (mounted && saved != null) await run(reviewSavings);
                  },
          ),
        ] else
          Text(l.tr('enableCategory')),
      ],
    ),
  );

  Widget dataReview(DeepAnalysisReview d) => AiCard(
    tint: service.accent,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.member('deep'), style: heading),
        Text(
          l.tr('actual') + ' · ' + l.monthLabel(day(d.month)),
          style: caption,
        ),
        Text(l.tr('entries') + ' · ' + l.digits(d.evidence.count.toString())),
        row(l.tr('flexible'), d.evidence.total),
        row(l.tr('maximum') + ' · ' + l.digits('20%'), d.evidence.capacity),
        if (d.evidence.capacity < d.monthlyTargetPaise)
          row(l.tr('gap'), d.monthlyTargetPaise - d.evidence.capacity),
        for (final e in d.eligiblePaise.entries)
          row(l.categoryName(e.key), e.value),
        if (d.priorPaise.isNotEmpty) ...[
          const Divider(),
          Text(
            l.monthLabel(day(DateTime(d.month.year, d.month.month - 1))),
            style: caption,
          ),
          for (final e in d.priorPaise.entries)
            row(l.categoryName(e.key), e.value),
          if (d.eligiblePaise.keys.any(d.priorPaise.containsKey)) ...[
            Text(l.tr('change'), style: caption),
            for (final e in d.eligiblePaise.entries)
              if (d.priorPaise[e.key] case final prior?)
                row(l.categoryName(e.key), e.value - prior, delta: true),
          ],
        ],
        const Divider(),
        if (d.monthlyCommitmentsPaise case final n?)
          row(l.tr('repeat') + ' · ' + l.tr('month'), n),
        row(l.tr('goal'), d.monthlyTargetPaise),
        Text(l.tr('idea')),
      ],
    ),
  );

  Widget choices() {
    const items = [
      (InsightTopic.budget, Icons.account_balance_wallet_outlined),
      (InsightTopic.category, Icons.donut_large),
      (InsightTopic.compare, Icons.trending_up),
      (InsightTopic.bills, Icons.receipt_long_outlined),
      (InsightTopic.purchase, Icons.shopping_bag_outlined),
      (InsightTopic.savings, Icons.flag_outlined),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final single =
            box.maxWidth < 278 ||
            MediaQuery.textScalerOf(context).scale(14) > 19;
        final tiles = [
          for (final (i, item) in items.indexed)
            Reveal(
              order: i,
              Semantics(
                selected: topic == item.$1,
                button: true,
                child: AiCard(
                  tint: topic == item.$1 ? service.accent : null,
                  padding: 14,
                  onTap: busy
                      ? null
                      : () {
                          FocusScope.of(context).unfocus();
                          setState(() => selectTopic(item.$1));
                        },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AiCard(
                            tint: service.accent,
                            radius: 11,
                            padding: 8,
                            child: Icon(item.$2, size: 19, color: service.end),
                          ),
                          const Spacer(),
                          if (topic == item.$1)
                            Icon(
                              Icons.check_circle,
                              size: 17,
                              color: service.accent,
                            ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Text(label(item.$1), style: aiLabel),
                      const SizedBox(height: 4),
                      Text(
                        l.tr(switch (item.$1) {
                          InsightTopic.budget => 'partial',
                          InsightTopic.category => 'limit',
                          InsightTopic.compare => 'change',
                          InsightTopic.bills => 'due',
                          InsightTopic.purchase => 'left',
                          InsightTopic.savings => 'goal',
                        }),
                        style: caption.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < tiles.length; i += single ? 1 : 2) ...[
              if (single)
                tiles[i]
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tiles[i]),
                      const SizedBox(width: 10),
                      Expanded(child: tiles[i + 1]),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }

  Widget intent() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: question,
        onChanged: (_) => setState(clearErrors),
        maxLength: 400,
        enabled: !busy,
        decoration: InputDecoration(
          hintText: l.tr('ask'),
          prefixIcon: const Icon(Icons.auto_awesome_outlined),
          counterText: '',
          errorMaxLines: 6,
          errorText: questionError ? error : null,
        ),
      ),
      if (question.text.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('${l.tr('footer')} ${l.tr('retained')}', style: caption),
        Wrap(
          children: [
            TextButton.icon(
              onPressed: busy || previewText(question.text).isEmpty
                  ? null
                  : () => run(askQuestion, asking: true),
              icon: const Icon(Icons.send_outlined),
              label: Text('${l.tr('send')} · 105B'),
            ),
            if (widget.canOpenChat && previewText(question.text).isNotEmpty)
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        final value = previewText(question.text);
                        if (widget.onChat case final open?) {
                          open(value);
                        } else {
                          Navigator.pop(context, value);
                        }
                      },
                icon: const Icon(Icons.chat_outlined),
                label: Text(l.tr('openChat')),
              ),
          ],
        ),
      ],
    ],
  );

  List<Widget> initial() => [
    Text(
      l.tr(widget.analysis ? 'strategyTitle' : 'chooseCheck'),
      style: aiTitle,
    ),
    aiGap,
    if (!widget.analysis) ...[
      intent(),
      aiGap,
      choices(),
    ] else ...[
      Text(l.tr('idea'), style: caption),
      aiGap,
    ],
    goalInputs(),
    aiGap,
    AiAction(
      l.tr('reviewLabel'),
      busy ? null : () => run(widget.analysis ? reviewSavings : preview),
    ),
  ];

  // Only highlight facts present in the approved snapshot. Pressure is a
  // categorical signal, independent of these local amounts.
  Widget highlight(FinancialSnapshot s) {
    final f = s.amounts;
    final (key, value) = switch (topic) {
      InsightTopic.purchase =>
        s.available >= f['pricePaise']!
            ? ('afterPurchase', s.available - f['pricePaise']!)
            : ('gap', f['pricePaise']! - s.available),
      InsightTopic.budget || InsightTopic.category => (
        s.available < 0 ? 'over' : 'left',
        s.available.abs(),
      ),
      InsightTopic.bills => ('late', f['overduePaise']!),
      InsightTopic.compare => (
        'change',
        f['spentPaise']! - f['previousPaise']!,
      ),
      InsightTopic.savings => ('goal', f['targetPaise']!),
    };
    final caution =
        key == 'over' || value > 0 && {'late', 'gap', 'change'}.contains(key);
    final tint = caution ? const Color(0xffffce70) : service.accent;
    return AiCard(
      tint: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                caution ? Icons.warning_amber_rounded : Icons.insights,
                size: 20,
                color: tint,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(l.tr(key), style: aiLabel)),
            ],
          ),
          Text(
            (key == 'change' && value > 0 ? '+' : '') + l.amount(value),
            style: aiTitle.copyWith(color: tint),
          ),
        ],
      ),
    );
  }

  List<Widget> results(FinancialSnapshot s) => [
    if (result case final a?) ...[
      Reveal(highlight(s)),
      aiGap,
      Reveal(
        order: 1,
        AiCard(
          tint: a.pressure == Pressure.high
              ? Colors.amber
              : AiService.prism.accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    a.attention ? Icons.warning_amber_rounded : Icons.insights,
                    color: AiService.prism.accent,
                  ),
                  Text('Prism · ${l.tr(a.pressure.name)}', style: heading),
                ],
              ),
              aiGap,
              Text(action(a.action), style: aiLabel),
              if (!specialist) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final other in switch (topic) {
                      InsightTopic.budget || InsightTopic.compare => [
                        InsightTopic.category,
                        InsightTopic.bills,
                      ],
                      InsightTopic.bills || InsightTopic.purchase => [
                        InsightTopic.budget,
                        InsightTopic.savings,
                      ],
                      _ => [InsightTopic.budget, InsightTopic.compare],
                    })
                      ActionChip(
                        label: Text(label(other)),
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                reset();
                                selectTopic(other);
                                question.clear();
                              }),
                      ),
                  ],
                ),
              ],
              if (a.attention) Text(l.tr('reviewLabel'), style: caption),
            ],
          ),
        ),
      ),
      aiGap,
    ],
    Reveal(
      AiCard(
        tint: service.accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: facts(s),
        ),
      ),
    ),
    for (int i = 0; i < s.plans.length; i++) ...[aiGap, comparison(s, i)],
    if (specialist) ...[
      aiGap,
      AiNotice(l.tr('idea')),
      OutlinedButton.icon(
        onPressed: busy
            ? null
            : () => Navigator.push(
                context,
                aiRoute<void>(
                  SavingsChallengeScreen(
                    language: l,
                    suggestedGoal: parsePaise(asciiDigits(target.text)),
                  ),
                ),
              ),
        icon: const Icon(Icons.calendar_month_outlined),
        label: Text(l.tr('planHint')),
      ),
    ],
    for (final reply in replies) ...[
      aiGap,
      Reveal(
        AiCard(
          tint: AiService.assistant.accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (reply.question case final q?) Text(q, style: caption),
              const Text('Sarvam 105B', style: aiLabel),
              const SizedBox(height: 8),
              if (topic == InsightTopic.purchase) ...[
                Text(l.tr('afterPurchase'), style: caption),
                row(
                  l.tr(
                    s.available >= s.amounts['pricePaise']! ? 'left' : 'gap',
                  ),
                  (s.available - s.amounts['pricePaise']!).abs(),
                ),
                Text(l.tr('budgetOnly'), style: caption),
              ],
              if (topic == InsightTopic.category ||
                  topic == InsightTopic.budget) ...[
                Text(l.tr('used', l.digits(s.usedPercent))),
                row(l.tr(s.available < 0 ? 'over' : 'left'), s.available.abs()),
              ],
              Text(reply.text),
              aiGap,
              Text(l.tr('footer'), style: caption),
            ],
          ),
        ),
      ),
    ],
    if (replies.isNotEmpty) ...[
      aiGap,
      TextField(
        controller: followUp,
        onChanged: (_) => setState(() {}),
        maxLength: 400,
        enabled: !busy,
        decoration: InputDecoration(hintText: l.tr('followUp')),
      ),
    ],
  ];

  Widget processing() => Center(
    child: SingleChildScrollView(
      padding: aiInset,
      child: Column(
        children: [
          const AiOrb(icon: Icons.hub_outlined),
          Text(
            l.tr('strategyTitle'),
            style: aiTitle,
            textAlign: TextAlign.center,
          ),
          aiGap,
          Text(l.amount(parsePaise(asciiDigits(target.text))!), style: heading),
          Text(
            '${l.tr('monthsCount')} · ${l.digits(duration.toString())}',
            style: caption,
          ),
          aiGap,
          Semantics(liveRegion: true, child: AiBadge(l.tr('working'))),
          aiGap,
          TextButton(
            onPressed: () => setState(reset),
            child: Text(l.tr('cancel')),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final reviewing = deep != null || snapshot != null;
    final processingStrategies = busy && deep != null;
    void back() {
      if (busy || reviewing) {
        setState(reset);
      } else {
        Navigator.maybePop(context);
      }
    }

    return PopScope<Object?>(
      canPop: !busy && !reviewing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && (busy || reviewing)) setState(reset);
      },
      child: AiScaffold(
        service,
        l,
        title: result != null && !specialist ? label(topic) : null,
        onBack: back,
        busy: busy && !processingStrategies,
        actions: [
          if (busy)
            IconButton(
              tooltip: l.tr('cancel'),
              icon: const Icon(Icons.close),
              onPressed: back,
            ),
        ],
        body: processingStrategies
            ? processing()
            : SingleChildScrollView(
                controller: scroll,
                key: ValueKey<Object?>(snapshot?.id ?? deep),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: aiInset,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!reviewing) ...[
                      ...initial(),
                      if (missing case final e?) ...[aiGap, evidenceCard(e)],
                    ] else ...[
                      if (deep case final d?) Reveal(dataReview(d)),
                      if (snapshot case final s?) ...results(s),
                      aiGap,
                      if (replies.isNotEmpty)
                        Text(l.tr('discussionConsent'), style: caption),
                      AiNotice('${l.tr('share')} ${l.tr('retained')}'),
                      aiGap,
                      AiAction(
                        deep != null
                            ? '${l.tr('allow')} · Token Factory'
                            : result == null
                            ? '${l.tr('allow')} · Prism'
                            : '${l.tr(replies.isEmpty ? 'discuss' : 'send')} · 105B',
                        busy ||
                                (replies.isNotEmpty &&
                                    previewText(followUp.text).isEmpty)
                            ? null
                            : () => run(deep != null ? analyse : share),
                        service: deep != null
                            ? service
                            : result == null
                            ? AiService.prism
                            : AiService.assistant,
                      ),
                      TextButton(
                        onPressed: busy ? null : () => setState(reset),
                        child: Text(l.tr('edit')),
                      ),
                    ],
                    if (error != null && !questionError) ...[
                      aiGap,
                      AiNotice(error!, error: true),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
