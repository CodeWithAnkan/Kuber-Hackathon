import '../ledger.dart';
import 'assistant_models.dart';
import 'assistant_tools.dart';
import 'savings_calculator.dart';

/// Pure projection of the injected ledger's transactional overview.
MonthSummary monthSummary(DateTime month, LedgerMonth overview) {
  final spent = overview.spent;
  final budget = overview.budget;
  return (
    month: monthKey(month),
    spentPaise: spent,
    budgetPaise: budget,
    remainingPaise: budget == null ? null : budget - spent,
    outstandingPaise: overview.outstanding,
  );
}

/// One dispatcher per submitted turn. No network, controller or write path.
final class PersonalAssistantTools implements AssistantReadTools {
  PersonalAssistantTools(
    this._ledger, {
    this.now = DateTime.now,
    Set<String> excluded = const {},
  }) : _excluded = Set.unmodifiable(excluded),
       _start = now();

  final Ledger _ledger;
  final DateTime Function() now;
  final DateTime _start;
  final Set<String> _excluded;
  final _ids = <String>{}, _signatures = <String>{};
  final _snapshots = <ConsentSnapshot>[];
  String? _turn;
  bool _discarded = false;
  final _categories =
      <
        String,
        ({ConsentSnapshot snapshot, int spent, Map<String, int> eligible})
      >{};

  @override
  void discard() {
    _discarded = true;
    for (final snapshot in _snapshots) {
      snapshot.invalidate();
    }
    _categories.clear();
  }

  void _checkActive() {
    if (_discarded) throw const AssistantFailure(FailureCode.cancelled);
    if (now().difference(_start) >= turnDeadline) {
      discard();
      throw const AssistantFailure(FailureCode.timeout);
    }
  }

  @override
  Future<PreparedTool> prepareCall(
    String turnId,
    AssistantToolCall call,
  ) async {
    _checkActive();
    try {
      final args = validateTool(call, _start);
      if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(turnId) ||
          (_turn ??= turnId) != turnId ||
          _ids.length >= maxToolCalls ||
          _ids.contains(call.id) ||
          !_signatures.add(toolSignature(call, args))) {
        throw const FormatException();
      }
      _ids.add(call.id);
      final result = await _prepare(turnId, call, args);
      _checkActive();
      if (result.snapshot case final snapshot?) _snapshots.add(snapshot);
      return result;
    } on AssistantFailure {
      rethrow;
    } on FormatException {
      throw const AssistantFailure(FailureCode.validation);
    } on ArgumentError {
      throw const AssistantFailure(FailureCode.validation);
    } catch (_) {
      throw const AssistantFailure(FailureCode.unavailable);
    }
  }

  Future<PreparedTool> _prepare(
    String turn,
    AssistantToolCall call,
    ToolArguments args,
  ) async {
    PreparedTool ready(
      ConsentSnapshot snapshot, {
      MonthSummary? summary,
      SavingsPlan? plan,
    }) => (snapshot: snapshot, summary: summary, plan: plan, draft: null);
    switch (args) {
      case ExpenseArguments():
        final batch = DraftBatch(newOperationId(), args.date, [
          for (final item in args.items)
            (
              operationId: newOperationId(),
              description: item.description,
              category: item.category,
              amountPaise: item.amountPaise,
              note: '',
            ),
        ], vendor: args.vendor);
        return (snapshot: null, summary: null, plan: null, draft: batch);
      case SavingsArguments():
        final baseline = _categories[args.month];
        if (baseline == null || !baseline.snapshot.approved)
          throw const AssistantFailure(FailureCode.forbidden);
        final plan = projectSavings(
          baselinePaise: baseline.spent,
          targetPaise: args.targetPaise,
          eligiblePaise: baseline.eligible,
          cuts: args.cuts,
        );
        return ready(
          ConsentSnapshot.savings(call, turn, _start, _month(args.month), plan),
          plan: plan,
        );
      case SummaryArguments():
        switch (args.tool) {
          case ToolName.outstanding:
            final today = day(_start),
                end = day(DateTime(_start.year, _start.month, _start.day + 7));
            int total = 0, count = 0, overdue = 0, upcoming = 0, undated = 0;
            for (final bill in await _ledger.bills()) {
              if (bill.paidOn != null) continue;
              count++;
              total += bill.paise;
              final due = bill.due;
              if (due == null) {
                undated++;
              } else if (due.compareTo(today) < 0) {
                overdue++;
              } else if (due.compareTo(end) < 0) {
                upcoming += bill.paise;
              }
            }
            return ready(
              ConsentSnapshot.outstanding(
                call,
                turn,
                _start,
                total: total,
                count: count,
                overdue: overdue,
                upcoming: upcoming,
                undated: undated,
              ),
            );
          case ToolName.recurring:
            int monthly = 0, annual = 0, monthlyCount = 0, annualCount = 0;
            for (final schedule in await _ledger.schedules()) {
              if (schedule.months == 1) {
                monthlyCount++;
                monthly += schedule.paise;
              } else if (schedule.months == 12) {
                annualCount++;
                annual += schedule.paise;
              }
            }
            return ready(
              ConsentSnapshot.recurring(
                call,
                turn,
                _start,
                monthlyCount: monthlyCount,
                monthlyPaise: monthly,
                annualCount: annualCount,
                annualPaise: annual,
              ),
            );
          case ToolName.compare:
            return ready(
              await _compare(call, turn, args.month!, args.previousMonth!),
            );
          case ToolName.month:
          case ToolName.categories:
          case ToolName.budget:
            final month = _month(args.month!);
            final overview = await _ledger.overview(month);
            final summary = monthSummary(month, overview);
            if (args.tool == ToolName.month) {
              return ready(
                ConsentSnapshot.month(
                  call.id,
                  turn,
                  summary,
                  _start,
                  source: call,
                ),
                summary: summary,
              );
            }
            final budget = args.tool == ToolName.budget;
            final snapshot = ConsentSnapshot.categories(
              call,
              turn,
              summary,
              _start,
              _rows(overview, budget),
              budget: budget,
            );
            if (!budget && !_discarded) {
              final eligible = <String, int>{};
              for (final entry in overview.expenses) {
                if (entry.managedByLoan ||
                    entry.billId != null ||
                    _excluded.contains(entry.category) ||
                    !discretionaryCategories.contains(entry.category))
                  continue;
                eligible[entry.category] =
                    (eligible[entry.category] ?? 0) + entry.paise;
              }

              _categories[args.month!] = (
                snapshot: snapshot,
                spent: overview.spent,
                eligible: eligible,
              );
            }
            return ready(snapshot);
          case ToolName.expenses:
          case ToolName.savings:
            throw const FormatException();
        }
    }
  }

  DateTime _month(String key) => DateTime.parse('${key}-01');

  List<CategoryTotal> _rows(LedgerMonth overview, bool budget) {
    final totals = <String, int>{};
    bool custom = false;
    for (final entry in overview.expenses) {
      final known = assistantCategories.contains(entry.category);
      if (!known) custom = true;
      final category = known ? entry.category : 'other';
      totals[category] = (totals[category] ?? 0) + entry.paise;
    }
    return [
      for (final name in assistantCategories)
        if (totals.containsKey(name) ||
            (budget && overview.limits.containsKey(name)))
          (
            category: name,
            spentPaise: totals[name] ?? 0,
            limitPaise: custom && name == 'other'
                ? null
                : overview.limits[name]?.paise,
          ),
    ];
  }

  Future<ConsentSnapshot> _compare(
    AssistantToolCall call,
    String turn,
    String current,
    String previous,
  ) {
    final partial = [current, previous].contains(monthKey(_start));
    Future<ComparisonPeriod> read(String key) async {
      final start = _month(key);
      final next = DateTime(start.year, start.month + 1);
      final cutoff = DateTime(start.year, start.month, _start.day + 1);
      final end = partial && cutoff.isBefore(next) ? cutoff : next;
      final expenses = await _ledger.expensesBetween(start, end);
      return (
        start: start,
        endExclusive: end,
        paise: expenses.fold<int>(0, (n, e) => n + e.paise),
      );
    }

    return _ledger.transaction(
      () async => ConsentSnapshot.comparison(
        call,
        turn,
        _start,
        await read(current),
        await read(previous),
      ),
    );
  }
}
