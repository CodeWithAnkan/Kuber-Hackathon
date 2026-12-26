import 'assistant/assistant_strings.dart';
import 'assistant/personal_language.dart';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import 'carbon.dart';
import 'ledger.dart';
import 'home_widgets.dart';

const _mint = Color(0xff8be3c8);
const _blue = Color(0xffa4bfff);
const _directions = ['Money lent', 'Money borrowed'];
const _modes = {
  InterestMode.none: 'No interest',
  InterestMode.annual: 'Annual simple interest',
  InterestMode.fullTerm: 'Full-term simple interest',
};

class LoansPage extends StatefulWidget {
  const LoansPage(this.ledger, {super.key});
  final Ledger ledger;

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  late Future<List<Loan>> records = widget.ledger.loans();
  final pages = PageController(keepPage: false);
  bool borrowed = false;
  bool animateIntro = false;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    const introKey = Key('loan-intro-played');
    final storage = PageStorage.of(context);
    animateIntro = storage.readState(context, identifier: introKey) != true;
    storage.writeState(context, true, identifier: introKey);
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void selectDirection(int index) {
    if (borrowed == (index == 1)) return;
    setState(() {
      borrowed = index == 1;
      animateIntro = false;
    });
    final duration = motionDuration(context, 300);
    if (duration == Duration.zero) {
      pages.jumpToPage(index);
    } else {
      pages.animateToPage(
        index,
        duration: duration,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void refresh() {
    syncHomeWidgets(widget.ledger);
    setState(() {
      animateIntro = false;
      records = widget.ledger.loans();
    });
  }

  Future<void> openForm({Loan? loan, bool payment = false}) async {
    final saved = await Navigator.push<bool>(
      context,
      editorRoute<bool>(
        context,
        _LoanForm(widget.ledger, borrowed, loan, payment),
      ),
    );
    if (mounted && saved == true) refresh();
  }

  Future<void> loanAction(Loan loan, TransactionAction action) async {
    if (action == TransactionAction.edit) {
      await openForm(loan: loan);
      return;
    }
    final payments = loan.payments;
    final deleting = action == TransactionAction.delete;
    final interest = payments.fold<int>(
      0,
      (total, payment) =>
          total + (payment.expenseId == null ? 0 : payment.interest),
    );
    final terms = loan.terms;
    final l = context.personal;
    final confirmed = deleting
        ? await confirmChange(
            context,
            'Delete loan?',
            l.index != 0
                ? [
                    '${terms.person} · ${context.cash(terms.principal)}',
                    if (payments.isNotEmpty)
                      context.label('This also deletes repayment history.'),
                    if (interest != 0)
                      "${context.label('Removed from spending')} · ${context.label('Interest')} ${context.cash(interest)}",
                    if (terms.countAsSpending &&
                        loan.balance(loan.lastDate).principal > 0)
                      "${context.label('Removed from spending')} · ${context.label('Principal')} ${context.cash(loan.balance(loan.lastDate).principal)}",
                    l.tr('irreversible'),
                  ].join('\n')
                : 'Remove the ${context.cash(terms.principal)} loan with ${terms.person}?'
                      '${payments.isEmpty ? "" : " This also deletes its repayment history."}'
                      '${interest == 0 ? "" : " Spending will decrease by ${money(interest)} in linked interest."}'
                      '${terms.countAsSpending && loan.balance(loan.lastDate).principal > 0 ? " This removes the unpaid principal from spending." : ""}'
                      ' This cannot be undone.',
            'Delete loan',
          )
        : await confirmChange(
            context,
            'Undo latest repayment?',
            l.index != 0
                ? [
                    '${context.cash(payments.last.amount)} · ${l.date(day(payments.last.date))}',
                    if (payments.last.expenseId != null)
                      "${context.label('Removed from spending')} · ${context.label('Interest')} ${context.cash(payments.last.interest)}",
                  ].join('\n')
                : 'Remove ${money(payments.last.amount)} paid on ${shortDate(payments.last.date)}?'
                      '${payments.last.expenseId == null ? "" : " This also removes the linked interest expense."}',
            'Undo',
          );
    if (!mounted || !confirmed || busy) return;
    setState(() => busy = true);
    try {
      if (deleting) {
        await widget.ledger.deleteLoan(loan);
      } else {
        await widget.ledger.undoRepayment(loan);
      }
      if (mounted) HapticFeedback.mediumImpact();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StaleLoan
                  ? context.label('Loan changed. Review the latest details.')
                  : context.label(
                      'Could not save the change. Please try again.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        busy = false;
        refresh();
      }
    }
  }

  Widget card(Loan loan) {
    final terms = loan.terms;
    final today = calendarDay(DateTime.now());
    final balance = loan.balance(today);
    final settled = balance.total == 0;
    final overdue = !settled && today.isAfter(terms.due);
    final status = context.label(
      settled
          ? 'Settled'
          : overdue
          ? 'Overdue'
          : 'Active',
    );
    final payments = loan.payments;
    final paid = payments.fold<int>(0, (sum, payment) => sum + payment.amount);
    final color = overdue ? const Color(0xffffc483) : _mint;
    final expansion = AnimationStyle(
      duration: motionDuration(context),
      curve: Curves.easeOutCubic,
    );
    return Glass(
      key: ValueKey(loan.id),
      padding: 14,
      child: ExpansionTile(
        key: PageStorageKey(loan.id),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: EdgeInsets.zero,
        showTrailingIcon: false,
        expansionAnimationStyle: expansion,
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Row(
          children: [
            _PaidRing(paid / (paid + balance.total), animateIntro),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          terms.person,
                          style: heading,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TransactionMenu(
                        name: terms.person,
                        paidBill: false,
                        onAction: (action) => loanAction(loan, action),
                      ),
                    ],
                  ),
                  Text(
                    settled
                        ? status
                        : "$status · ${context.label('Due')} ${context.personal.date(day(terms.due))}",
                    style: caption.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            children: [
              const Icon(Icons.unfold_more, size: 16, color: silver),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  context.label(settled ? 'Repaid' : 'Outstanding'),
                  style: caption,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: LedgerAmount(
                    initial: animateIntro
                        ? 0
                        : (settled ? paid : balance.total),
                    paise: settled ? paid : balance.total,
                    style: heading,
                  ),
                ),
              ),
            ],
          ),
        ),
        children: [
          if (!settled) _Allocation(balance.principal, balance.interest),
          const SizedBox(height: 16),
          if (!settled)
            FilledButton.icon(
              icon: const Icon(Icons.payments_outlined, size: 19),
              onPressed: () => openForm(loan: loan, payment: true),
              label: Text(context.label('Record repayment')),
            ).withPress(),
          ExpansionTile(
            key: const PageStorageKey('terms'),
            expansionAnimationStyle: expansion,
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: Text(context.label('Loan terms')),
            leading: const Icon(Icons.description_outlined, size: 20),
            children: [
              _Detail(
                context.label('Principal'),
                context.cash(terms.principal),
              ),
              _Detail(
                context.label('Started'),
                context.personal.date(day(terms.start)),
              ),
              _Detail(
                context.personal.index == 0
                    ? 'Due (${terms.days} days)'
                    : "${context.label('Duration in days')} · ${context.personal.digits('${terms.days}')} · ${context.label('Due')}",
                context.personal.date(day(terms.due)),
              ),
              _Detail(
                context.label('Interest'),
                _interestLabel(context, terms),
              ),
              if (terms.countAsSpending)
                _Detail(
                  context.label('In spending'),
                  context.cash(balance.principal),
                ),
            ],
          ).withPress(),
          if (payments.isNotEmpty)
            ExpansionTile(
              key: const PageStorageKey('repayments'),
              expansionAnimationStyle: expansion,
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              leading: const Icon(Icons.history, size: 20),
              title: Text(
                "${context.label('Repayments')} (${context.personal.digits('${payments.length}')})",
              ),
              subtitle: Text(
                "${context.cash(paid)} ${context.label('paid')}",
                style: caption,
              ),
              children: [
                for (final payment in payments.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      children: [
                        _Detail(
                          context.personal.date(day(payment.date)),
                          context.cash(payment.amount),
                        ),
                        _Allocation(
                          payment.amount - payment.interest,
                          payment.interest,
                        ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.undo, size: 18),
                  onPressed: () =>
                      loanAction(loan, TransactionAction.undoPayment),
                  label: Text(context.label('Undo latest repayment')),
                ).withPress(),
              ],
            ).withPress(),
        ],
      ).withPress(),
    );
  }

  Widget directionPage(bool showBorrowed) => IgnorePointer(
    ignoring: borrowed != showBorrowed,
    child: ListView(
      key: PageStorageKey(showBorrowed),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        FilledButton.icon(
          onPressed: () => openForm(),
          icon: const Icon(Icons.add),
          label: Text(
            context.label(
              showBorrowed ? 'Add money borrowed' : 'Add money lent',
            ),
          ),
        ).withPress(),
        FutureBuilder<List<Loan>>(
          future: records,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return TextButton(
                onPressed: refresh,
                child: Text(context.label('Could not load loans. Retry')),
              ).withPress();
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final visible = snapshot.requireData.where(
              (loan) => loan.terms.borrowed == showBorrowed,
            );
            return Column(
              children: [
                const SizedBox(height: 16),
                if (visible.isEmpty)
                  Text(
                    context.label('No loans recorded here yet.'),
                    style: caption,
                  ),
                for (final loan in visible) ...[
                  card(loan),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: appBackButton(context),
      title: Text(context.label('Loans')),
    ),
    body: SafeArea(
      child: AbsorbPointer(
        absorbing: busy,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Segments(
                _directions,
                borrowed ? 1 : 0,
                selectDirection,
                pillKey: const Key('loan-direction-pill'),
              ),
            ),
            Expanded(
              child: PageView(
                controller: pages,
                physics: const NeverScrollableScrollPhysics(),
                children: [directionPage(false), directionPage(true)],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

String _interestLabel(BuildContext context, LoanTerms terms) {
  if (context.personal.index != 0) {
    if (terms.mode == InterestMode.none) return context.label('No interest');
    return "${context.personal.digits(money(terms.rateBps).substring(1))}% · ${context.label(terms.mode == InterestMode.prorated ? 'Prorated' : _modes[terms.mode]!)}";
  }
  if (terms.mode == InterestMode.none) return 'None';
  final basis = switch (terms.mode) {
    InterestMode.annual => 'annual',
    InterestMode.prorated => 'prorated over term',
    _ => 'fixed for term',
  };
  return '${money(terms.rateBps).substring(1)}% $basis';
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(label, style: caption)),
        Flexible(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}

class _PaidRing extends StatelessWidget {
  const _PaidRing(this.fraction, this.animateIntro);
  final bool animateIntro;
  final double fraction;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motionDuration(context, 350),
    curve: Curves.easeOutCubic,
    tween: Tween(begin: animateIntro ? 0.0 : fraction, end: fraction),
    builder: (context, value, _) => SizedBox.square(
      dimension: 68,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            left: 3,
            top: 3,
            right: 3,
            bottom: 3,
            child: CircularProgressIndicator(
              strokeAlign: CircularProgressIndicator.strokeAlignInside,
              value: value,
              strokeWidth: 3.5,
              strokeCap: StrokeCap.round,
              backgroundColor: edge,
              color: _mint,
              semanticsLabel: context.label('Repaid'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(13),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.personal.digits('${(value * 100).floor()}%'),
                    style: heading.copyWith(fontSize: 14, height: 1.1),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.label('paid'),
                    style: caption.copyWith(fontSize: 11, height: 1.1),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Allocation extends StatelessWidget {
  const _Allocation(this.principal, this.interest);
  final int principal, interest;

  Widget part(String label, int value, Color color) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.circle, color: color, size: 9),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: caption)),
          ],
        ),
        const SizedBox(height: 4),
        LedgerAmount(
          initial: value,
          paise: value,
          style: heading.copyWith(fontSize: 16),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ColoredBox(
          color: _blue,
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: motionDuration(context),
              curve: Curves.easeOutCubic,
              widthFactor: principal / (principal + interest),
              child: const ColoredBox(color: _mint, child: SizedBox(height: 7)),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          part(context.label('Principal'), principal, _mint),
          const SizedBox(width: 10),
          part(context.label('Interest'), interest, _blue),
        ],
      ),
    ],
  );
}

class _LoanForm extends StatefulWidget {
  const _LoanForm(this.ledger, this.borrowed, this.loan, this.payment);
  final Ledger ledger;
  final bool borrowed, payment;
  final Loan? loan;

  @override
  State<_LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends State<_LoanForm> {
  final form = GlobalKey<FormState>();
  final operation = newOperationId();
  late final LoanTerms? original = widget.payment ? null : widget.loan?.terms;
  late final termsLocked =
      !widget.payment && widget.loan?.payments.isNotEmpty == true;
  late bool countAsSpending = original?.countAsSpending ?? false;
  late String person = original?.person ?? '';
  late String days = original?.days.toString() ?? '';
  late String rate = original == null || original!.rateBps == 0
      ? ''
      : money(original!.rateBps).substring(1);
  late bool prorate = original?.mode == InterestMode.prorated;
  late InterestMode mode = prorate
      ? InterestMode.fullTerm
      : original?.mode ?? InterestMode.none;
  late DateTime date = original?.start ?? calendarDay(DateTime.now());
  late final amount = TextEditingController(
    text: original == null ? '' : money(original!.principal).substring(1),
  );
  bool saving = false;
  String? error;

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  int get duration => int.tryParse(asciiDigits(days)) ?? 0;
  // Interest can make a payoff longer than the original principal.
  int? get enteredAmount =>
      parsePaise(asciiDigits(amount.text), maxDigits: widget.payment ? 15 : 10);
  int get rateBps =>
      mode == InterestMode.none ? 0 : parsePaise(asciiDigits(rate)) ?? 0;
  LoanTerms? get terms {
    final principal = enteredAmount;
    if (person.trim().isEmpty ||
        principal == null ||
        duration < 1 ||
        duration > 36500 ||
        rateBps > 999999 ||
        (mode != InterestMode.none && rateBps == 0))
      return null;
    return LoanTerms(
      person: person.trim(),
      borrowed: widget.borrowed,
      countAsSpending: countAsSpending,
      principal: principal,
      start: date,
      days: duration,
      mode: mode == InterestMode.fullTerm && prorate
          ? InterestMode.prorated
          : mode,
      rateBps: rateBps,
    );
  }

  Future<void> chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: widget.payment ? widget.loan!.lastDate : DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (mounted && selected != null)
      setState(() => date = calendarDay(selected));
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (widget.payment) {
        await widget.ledger.repay(
          widget.loan!,
          enteredAmount!,
          date,
          operationId: operation,
        );
      } else if (termsLocked) {
        await widget.ledger.updateLoanDetails(
          widget.loan!,
          person,
          countAsSpending: countAsSpending,
        );
      } else {
        await widget.ledger.saveLoan(
          terms!,
          operationId: operation,
          original: widget.loan,
        );
      }
      if (mounted) {
        HapticFeedback.mediumImpact();
        Navigator.pop(context, true);
      }
    } on StaleLoan {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.label('Loan changed. Review the latest balance.'),
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted)
        setState(() {
          error = 'Could not save. Check the details and try again.';
          saving = false;
        });
    }
  }

  Widget paymentSummary(Loan loan) {
    final balance = loan.balance(date);
    final payoff = loan.balance(DateTime.now()).total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(loan.terms.person, style: heading),
        const SizedBox(height: 12),
        Text(context.label('Outstanding'), style: caption),
        Align(
          alignment: Alignment.centerLeft,
          child: LedgerAmount(
            initial: balance.total,
            paise: balance.total,
            style: heading.copyWith(fontSize: 30),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            backgroundColor: _mint,
            foregroundColor: coal,
          ),
          icon: const Icon(Icons.done_all_rounded),
          onPressed: () {
            FocusScope.of(context).unfocus();
            setState(() {
              date = calendarDay(DateTime.now());
              amount.text = money(payoff).substring(1);
            });
          },
          label: Text(
            "${context.label('Settle today')} · ${context.cash(payoff)}",
          ),
        ).withPress(),
      ],
    );
  }

  Widget allocationPreview(Loan loan) {
    final balance = loan.balance(date);
    final value = enteredAmount;
    final valid = value != null && value <= balance.total;
    final interest = valid ? balance.allocate(value) : 0;
    return AnimatedSize(
      duration: motionDuration(context),
      curve: Curves.easeOutCubic,
      child: valid
          ? Column(
              children: [
                _Allocation(value - interest, interest),
                const SizedBox(height: 12),
                _Detail(
                  context.label('Balance after payment'),
                  context.cash(balance.total - value),
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
  }

  List<Widget> termFields() {
    final preview = terms;
    return [
      TextFormField(
        initialValue: days,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: context.label('Duration in days'),
        ),
        onChanged: (value) => setState(() => days = value),
        validator: (_) => duration < 1 || duration > 36500
            ? (context.personal.index == 0
                  ? 'Enter 1 to 36500 days'
                  : context.personal.digits('1–36500'))
            : null,
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<InterestMode>(
        initialValue: mode,
        isExpanded: true,
        decoration: InputDecoration(labelText: context.label('Interest')),
        items: [
          for (final entry in _modes.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(context.label(entry.value)),
            ),
        ],
        onChanged: (value) {
          setState(() => mode = value!);
        },
      ).withPress(),
      if (mode != InterestMode.none) ...[
        const SizedBox(height: 16),
        TextFormField(
          initialValue: rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: mode == InterestMode.annual
                ? context.label('Annual rate (%)')
                : context.label('Full-term rate (%)'),
          ),
          onChanged: (value) => setState(() => rate = value),
          validator: (_) => rateBps < 1 || rateBps > 999999
              ? (context.personal.index == 0
                    ? 'Enter 0.01 to 9999.99%'
                    : context.personal.digits('0.01–9999.99%'))
              : null,
        ),
        if (mode == InterestMode.fullTerm) ...[
          const SizedBox(height: 14),
          Text(context.label('Early repayment'), style: caption),
          const SizedBox(height: 8),
          Segments(const ['Fixed', 'Prorated'], prorate ? 1 : 0, (index) {
            setState(() => prorate = index == 1);
          }),
        ],
        const SizedBox(height: 8),
        Text(
          mode == InterestMode.annual
              ? context.label(
                  'Daily on remaining principal through the due date, using a 365-day year.',
                )
              : prorate
              ? context.label(
                  'Interest follows days elapsed and remaining principal, up to the agreed term.',
                )
              : context.label(
                  'The full interest applies even when settled early.',
                ),
          style: caption,
        ),
      ],
      if (preview != null) ...[
        const SizedBox(height: 16),
        Text(
          "${context.label('Due')} ${context.personal.date(day(preview.due))} · ${context.label('Interest')} ${context.cash(preview.maturityInterest)}",
        ),
        Text(
          "${context.label('Total at maturity')} ${context.cash(preview.principal + preview.maturityInterest)}",
          style: heading,
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        leading: appBackButton(context),
        title: Text(
          context.label(
            widget.payment
                ? 'Record repayment'
                : original != null
                ? 'Edit loan'
                : _directions[widget.borrowed ? 1 : 0],
          ),
        ),
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: saving,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Glass(
                padding: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.payment)
                      paymentSummary(widget.loan!)
                    else
                      TextFormField(
                        initialValue: person,
                        decoration: InputDecoration(
                          labelText: context.label('Person'),
                        ),
                        onChanged: (value) => setState(() => person = value),
                        validator: (_) => person.trim().isEmpty
                            ? context.label('Enter a name')
                            : null,
                      ),
                    if (termsLocked)
                      Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          context.label(
                            'To change the financial terms, undo the recorded repayments first.',
                          ),
                          style: caption,
                        ),
                      )
                    else ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_outlined),
                        title: Text(
                          "${context.label(widget.payment ? 'Payment date' : 'Start date')} ${context.personal.date(day(date))}",
                        ),
                        onTap: chooseDate,
                      ).withPress(),
                      RupeeField(
                        controller: amount,
                        label: widget.payment ? 'Repayment' : 'Principal',
                        onChanged: (_) => setState(() {}),
                        validator: (_) {
                          final paise = enteredAmount;
                          if (paise == null)
                            return context.label(
                              'Enter a positive amount with up to two decimals',
                            );
                          if (widget.payment &&
                              paise > widget.loan!.balance(date).total)
                            return context.label('Amount exceeds balance');
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      if (widget.payment)
                        allocationPreview(widget.loan!)
                      else
                        AnimatedSize(
                          duration: motionDuration(context),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: termFields(),
                          ),
                        ),
                    ],
                    if (!widget.payment && !widget.borrowed)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: countAsSpending,
                        onChanged: saving
                            ? null
                            : (value) => setState(
                                () => countAsSpending = value ?? false,
                              ),
                        title: Text(context.label('Count as spending')),
                        subtitle: Text(
                          context.label(
                            'Only unpaid principal counts toward daily spending and the budget on the lending date.',
                          ),
                          style: caption,
                        ),
                      ).withPress(),
                    if (error != null)
                      Text(
                        context.label(error!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    const SizedBox(height: 18),
                    FormActions(
                      saving: saving,
                      onSave: save,
                      label: widget.payment
                          ? 'Save repayment'
                          : original == null
                          ? 'Save loan'
                          : 'Save changes',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
