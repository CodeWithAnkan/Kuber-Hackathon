import 'dart:async';
import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart';
import 'assistant_config.dart';
import 'assistant_controller.dart' show previewText;
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_tools.dart';
import 'assistant_transport.dart';
import 'insights.dart';
import 'savings_companion.dart';
import 'deep_analysis.dart';
import 'document_screen.dart';
import 'member_words.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    super.key,
    required this.ledger,
    required this.language,
    required this.transport,
    required this.excluded,
    this.canOpenChat = false,
    this.now = DateTime.now,
  });
  final Ledger ledger;
  final AssistantLanguage language;
  final AssistantTransport transport;
  final Set<String> excluded;
  final bool canOpenChat;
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
  InsightTopic topic = InsightTopic.budget;
  String category = 'dining';
  bool busy = false;
  FinancialSnapshot? snapshot;
  DeepAnalysisReview? deep;
  bool specialist = false;
  Assessment? result;
  final replies = <({String? question, String text})>[];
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
    final token = ++generation;
    setState(() {
      busy = true;
      error = null;
      questionError = asking;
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
            'noExplanation',
          FailureCode.offline => 'offline',
          FailureCode.validation when asking => 'questionFailed',
          FailureCode.validation when result != null => 'noExplanation',
          FailureCode.validation => 'assessmentFailed',
          _ => 'error',
        });
    } catch (_) {
      if (token == generation) error = l.tr('error');
    } finally {
      if (token == generation) setState(() => busy = false);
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
    final s = await FinancialSnapshot.read(
      widget.ledger,
      topic,
      widget.now(),
      category: category,
      excluded: widget.excluded,
      price: cost,
      reserve: keep,
      target: goal,
    );
    if (generation != token) return;
    if (s == null) {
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
    final data = await DeepAnalysisReview.read(
      widget.ledger,
      widget.now(),
      targetPaise: parsePaise(asciiDigits(target.text))!,
      months: duration!,
      excluded: widget.excluded,
    );
    if (token != generation) return;
    if (data == null) {
      error = l.tr('insufficient');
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
          enabled: !busy,
          onChanged: (_) => setState(() => error = null),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            prefixText: '₹ ',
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
        Text((delta && value > 0 ? '+' : '') + l.amount(value), style: heading),
      ],
    ),
  );
  List<Widget> facts(FinancialSnapshot s) {
    final now = s.created;
    final last = day(DateTime(now.year, now.month - 1));
    final prior = day(DateTime(now.year, now.month - 2));
    final historical =
        topic == InsightTopic.compare || topic == InsightTopic.savings;
    final labels = {
      'budgetPaise': l.tr('budget'),
      'spentPaise': historical ? l.monthLabel(last) : l.tr('spent'),
      'previousPaise': l.monthLabel(prior),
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
        (historical
                ? l.tr('actual')
                : topic == InsightTopic.bills
                ? l.tr('date')
                : l.tr('partial')) +
            ' · ' +
            l.date(day(now)),
        style: caption,
      ),
      for (final e in s.amounts.entries) row(labels[e.key]!, e.value),
      if (s.amounts.containsKey('budgetPaise')) row(l.tr('left'), s.available),
      if (topic == InsightTopic.purchase)
        row(l.tr('gap'), max(0, s.amounts['pricePaise']! - s.available)),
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
        for (final key in categories)
          row(
            l.categoryName(key) +
                (topic == InsightTopic.compare
                    ? ' · ' + l.amount(s.spending[key] ?? 0)
                    : ''),
            change(key),
            delta: topic == InsightTopic.compare,
          ),
      ],
      for (final (i, plan) in s.plans.indexed) ...[
        const Divider(),
        Text(option(i + 1), style: heading),
        for (final c in plan.cuts)
          row(l.categoryName(c.category), -c.proposedReductionPaise),
        row(l.tr('project'), plan.projectedSpendPaise),
        row(
          l.tr('gap') + (specialist ? ' · ' + l.tr('month') : ''),
          plan.shortfallPaise,
        ),
        if (specialist) ...[
          row(
            l.member('projected') +
                ' · ' +
                l.digits(duration.toString()) +
                ' ×',
            plan.potentialReductionPaise * duration!,
          ),
          row(l.tr('goalTotal'), parsePaise(asciiDigits(target.text))!),
          row(
            l.tr('gap'),
            max(
              0,
              parsePaise(asciiDigits(target.text))! -
                  plan.potentialReductionPaise * duration!,
            ),
          ),
        ],
      ],
    ];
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
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(l.tr('insights')),
      actions: [
        if (busy)
          IconButton(
            tooltip: l.tr('cancel'),
            icon: const Icon(Icons.close),
            onPressed: () => setState(reset),
          ),
      ],
      bottom: busy
          ? PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(semanticsLabel: l.tr('working')),
            )
          : null,
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            key: ValueKey<Object?>(snapshot?.id ?? deep),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (deep case final d?) ...[
                  Glass(
                    padding: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l.member('deep'), style: heading),
                        Text(
                          l.tr('actual') + ' · ' + l.monthLabel(day(d.month)),
                          style: caption,
                        ),
                        for (final e in d.eligiblePaise.entries)
                          row(l.categoryName(e.key), e.value),
                        if (d.priorPaise.isNotEmpty) ...[
                          const Divider(),
                          Text(
                            l.monthLabel(
                              day(DateTime(d.month.year, d.month.month - 1)),
                            ),
                            style: caption,
                          ),
                          for (final e in d.priorPaise.entries)
                            row(l.categoryName(e.key), e.value),
                          if (d.eligiblePaise.keys.any(
                            d.priorPaise.containsKey,
                          )) ...[
                            Text(l.tr('change'), style: caption),
                            for (final e in d.eligiblePaise.entries)
                              if (d.priorPaise[e.key] case final prior?)
                                row(
                                  l.categoryName(e.key),
                                  e.value - prior,
                                  delta: true,
                                ),
                          ],
                        ],
                        const Divider(),
                        if (d.monthlyCommitmentsPaise case final n?)
                          row(l.tr('repeat') + ' · ' + l.tr('month'), n),
                        row(l.tr('goal'), d.monthlyTargetPaise),
                        Text(l.tr('idea')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(l.tr('share') + ' ' + l.tr('retained')),
                  FilledButton(
                    onPressed: busy ? null : () => run(analyse),
                    child: Text(l.tr('allow') + ' · Token Factory'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(reset),
                    child: Text(l.tr('edit')),
                  ),
                ] else if (snapshot == null) ...[
                  Text(l.tr('footer') + ' ' + l.tr('retained'), style: caption),
                  TextField(
                    controller: question,
                    onChanged: (_) => setState(clearErrors),
                    maxLength: 400,
                    enabled: !busy,
                    decoration: InputDecoration(
                      labelText: l.tr('ask'),
                      errorMaxLines: 5,
                      errorText: questionError ? error : null,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy || previewText(question.text).isEmpty
                        ? null
                        : () => run(askQuestion, asking: true),
                    icon: const Icon(Icons.send_outlined),
                    label: Text(l.tr('send') + ' · 105B'),
                  ),
                  if (widget.canOpenChat &&
                      previewText(question.text).isNotEmpty)
                    TextButton.icon(
                      onPressed: busy
                          ? null
                          : () =>
                                Navigator.of(context)
                                    .pop(previewText(question.text)),
                      icon: const Icon(Icons.chat_outlined),
                      label: Text(l.tr('openChat')),
                    ),
                  const Divider(height: 32),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final t in InsightTopic.values)
                        ChoiceChip(
                          label: Text(label(t)),
                          selected: t == topic,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => selectTopic(t)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(l.tr('${topic.name}Q'), style: heading),
                  const SizedBox(height: 12),
                  if (topic == InsightTopic.category)
                    DropdownButton<String>(
                      value: category,
                      isExpanded: true,
                      items: [
                        for (final key in assistantCategories)
                          DropdownMenuItem(
                            value: key,
                            child: Text(l.categoryName(key)),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              category = v!;
                              error = null;
                            }),
                    ),
                  if (topic == InsightTopic.category &&
                      !questionError &&
                      error != null)
                    message(error!),
                  if (topic == InsightTopic.purchase) ...[
                    amountField(price, 'purchase'),
                    const SizedBox(height: 14),
                    amountField(reserve, 'reserve', optional: true),
                  ],
                  if (topic == InsightTopic.savings) ...[
                    amountField(target, 'goalTotal'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: months,
                      enabled: !busy,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l.tr('monthsCount'),
                        errorMaxLines: 5,
                        errorText: showFieldErrors && duration == null
                            ? l.tr('invalidMonths')
                            : null,
                      ),
                      onChanged: (_) => setState(() => error = null),
                    ),
                    if (monthly case final n?) row(l.tr('goal'), n),
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => run(reviewSavings),
                      icon: const Icon(Icons.insights),
                      label: Text(l.member('deep')),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy ? null : () => run(preview),
                    child: Text(l.tr('reviewLabel')),
                  ),
                  const Divider(height: 32),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: Text(l.member('capture')),
                    onPressed: busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DocumentScreen(
                                ledger: widget.ledger,
                                language: l,
                                transport: widget.transport,
                              ),
                            ),
                          ),
                  ),
                ] else ...[
                  Glass(
                    padding: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (specialist)
                          Text(
                            l.member('deep') + ' · Token Factory',
                            style: caption,
                          ),
                        ...facts(snapshot!),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (result case final a?)
                    Glass(
                      padding: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Prism · ' + l.tr(a.pressure.name),
                            style: heading,
                          ),
                          Text(action(a.action)),
                          if (a.attention)
                            Text(l.tr('reviewLabel'), style: caption),
                        ],
                      ),
                    ),
                  for (final reply in replies) ...[
                    const SizedBox(height: 12),
                    if (reply.question case final q?) Text(q, style: caption),
                    Text('105B', style: heading),
                    Text(reply.text),
                    Text(l.tr('footer'), style: caption),
                  ],
                  if (replies.isNotEmpty)
                    TextField(
                      controller: followUp,
                      onChanged: (_) => setState(() {}),
                      maxLength: 400,
                      enabled: !busy,
                      decoration: InputDecoration(labelText: l.tr('followUp')),
                    ),
                  Text(l.tr('share') + ' ' + l.tr('retained')),
                  FilledButton(
                    onPressed:
                        busy ||
                            (replies.isNotEmpty &&
                                previewText(followUp.text).isEmpty)
                        ? null
                        : () => run(share),
                    child: Text(
                      result == null
                          ? l.tr('allow') + ' · Prism'
                          : l.tr(replies.isEmpty ? 'discuss' : 'send') +
                                ' · 105B',
                    ),
                  ),
                  if (!busy)
                    TextButton(
                      onPressed: () => setState(reset),
                      child: Text(l.tr('edit')),
                    ),
                ],
                if (error != null &&
                    !questionError &&
                    (snapshot != null || topic != InsightTopic.category))
                  message(error!),
                if (snapshot == null && !busy)
                  SavingsCompanion(language: l, transport: widget.transport),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget message(String text) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
