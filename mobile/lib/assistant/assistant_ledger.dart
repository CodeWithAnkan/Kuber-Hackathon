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
  // Never included in a ConsentSnapshot or a ChatTurn.
  final localDetails = <String, Map<String, dynamic>>{};
  Future<LocalProjection?> savings(int target, {int? offset}) async {
    final result = await suggestSavings(
      _ledger,
      _start,
      target,
      _excluded,
      offset: offset,
    );
    _checkActive();
    return result;
  }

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
        localDetails[call.id] = {'partial': args.month == monthKey(_start)};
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
            final bills = await _ledger.bills();
            localDetails[call.id] = {
              'bills': [
                for (final b in bills)
                  if (b.paidOn == null)
                    {
                      'label': b.vendor,
                      'due': b.due,
                      'amount': b.paise,
                      'recurring': b.scheduleId != null,
                    },
              ],
            };
            for (final bill in bills) {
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
            final schedules = await _ledger.schedules();
            localDetails[call.id] = {
              'schedules': [
                for (final b in schedules)
                  {
                    'label': b.vendor,
                    'due': day(b.next),
                    'amount': b.paise,
                    'months': b.months,
                  },
              ],
            };
            for (final schedule in schedules) {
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
            final all = await _ledger.overview(month);
            final overview =
                args.tool == ToolName.categories &&
                    args.month == monthKey(_start)
                ? LedgerMonth(
                    all.bills,
                    all.expenses
                        .where(
                          (entry) => entry.date.compareTo(day(_start)) <= 0,
                        )
                        .toList(),
                    all.budget,
                    all.budgetRevision,
                    all.limits,
                    all.activeSchedules,
                  )
                : all;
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
            localDetails[call.id] = {
              'categories': [
                for (final r in categoryRows(overview, budget))
                  {
                    'category': r.category,
                    'spentPaise': r.spentPaise,
                    if (budget) ...{
                      'limitPaise': r.limitPaise,
                      'remainingPaise': r.limitPaise == null
                          ? null
                          : r.limitPaise! - r.spentPaise,
                    },
                  },
              ],
            };
            final snapshot = ConsentSnapshot.categories(
              call,
              turn,
              summary,
              _start,
              _rows(overview, budget),
              budget: budget,
            );
            if (!budget && !_discarded) {
              final eligible = eligibleSpending(overview.expenses, _excluded);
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

  static List<CategoryTotal> categoryRows(LedgerMonth overview, bool budget) {
    final totals = <String, int>{};
    for (final e in overview.expenses) {
      final key = e.category.trim().toLowerCase();
      totals[key] = (totals[key] ?? 0) + e.paise;
    }
    return [
      for (final key in {...totals.keys, if (budget) ...overview.limits.keys})
        (
          category: key,
          spentPaise: totals[key] ?? 0,
          limitPaise: overview.limits[key]?.paise,
        ),
    ]..sort((a, b) => b.spentPaise.compareTo(a.spentPaise));
  }

  List<CategoryTotal> _rows(LedgerMonth overview, bool budget) {
    final totals = <String, int>{};
    bool custom = false;
    for (final entry in overview.expenses) {
      final key = entry.category.trim().toLowerCase();
      final known = assistantCategories.contains(key);
      if (!known) custom = true;
      final category = known ? key : 'other';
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
