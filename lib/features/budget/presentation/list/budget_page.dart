import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/widgets/month_picker_bottom_sheet.dart';
import '../form/add_budget_page.dart';
import '../form/monthly_plan_page.dart';
import '../detail/budget_detail_page.dart';
import '../model/budget_view_data.dart';
import '../viewmodel/budget_viewmodel.dart';
import 'widgets/budget_card.dart';
import 'widgets/budget_header.dart';
import 'widgets/monthly_summary_card.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  late final BudgetViewModel _viewModel;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _viewModel = getIt<BudgetViewModel>();
  }

  void _addBudget() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddBudgetPage(initialStartDate: _selectedMonth),
      ),
    );
  }

  Widget _copyAction(bool empty) {
    final target = _selectedMonth;
    final previous = DateTime(target.year, target.month - 1);
    void open() => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MonthlyPlanPage(target: target)),
    );
    final label = 'Copy from ${DateFormat.yMMMM().format(previous)}';
    if (!empty) {
      return Padding(
        padding: const EdgeInsets.only(left: 16, right: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Categories',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Budget options',
              onSelected: (_) => open(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'copy', child: Text(label)),
              ],
            ),
          ],
        ),
      );
    }
    return LiveData<List<BudgetViewData>>(
      key: ValueKey(previous),
      label: 'previous budgets',
      load: () => _viewModel.watchBudgetDefinitions(previous),
      builder: (context, source) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: source.isEmpty
            ? TextButton.icon(
                onPressed: open,
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy from another month'),
              )
            : FilledButton.icon(
                onPressed: open,
                icon: const Icon(Icons.copy_rounded),
                label: Text(label),
              ),
      ),
    );
  }

  void _prevMonth() => setState(() {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
  });

  void _nextMonth() => setState(() {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
  });

  Future<void> _pickMonth() async {
    final picked = await showMonthPickerBottomSheet(
      context: context,
      initialMonth: _selectedMonth,
    );
    if (picked != null && mounted) {
      setState(() => _selectedMonth = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLow,
      body: Column(
        children: [
          // Header
          BudgetHeader(
            selectedMonth: _selectedMonth,
            onPrev: _prevMonth,
            onNext: _nextMonth,
            onMonthTap: _pickMonth,
            onAdd: _addBudget,
          ),

          // List + monthly summary
          Expanded(
            child: LiveData<List<BudgetViewData>>(
              key: ValueKey(_selectedMonth),
              label: 'budgets',
              load: () => _viewModel.watchAllBudgets(_selectedMonth),
              builder: (context, budgets) {
                return ListView(
                  padding: const EdgeInsets.only(bottom: 88),
                  children: [
                    // ── Monthly summary card ──────────────────────────────
                    MonthlySummaryCard(budgets: budgets),
                    _copyAction(budgets.isEmpty),
                    // ── Budget list ───────────────────────────────────────
                    if (budgets.isEmpty)
                      ListFeedback(
                        icon: Icons.pie_chart_outline,
                        title:
                            'Plan spending for ${DateFormat.yMMMM().format(_selectedMonth)}',
                        message:
                            'Choose an expense category and set a spending limit.',
                        action: 'Add budget',
                        onAction: _addBudget,
                      )
                    else
                      ...List.generate(budgets.length, (i) {
                        final budget = budgets[i];
                        return Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            i == 0 ? 8 : 0,
                            16,
                            8,
                          ),
                          child: BudgetCard(
                            budget: budget,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BudgetDetailPage(
                                  budgetId: budget.id,
                                  month: budget.startDate,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),

                    const SizedBox(height: 8),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
