import 'package:flutter/material.dart';
import '../../../../core/di/injector.dart';
import '../../../budget/presentation/viewmodel/budget_viewmodel.dart';
import '../../../transactions/presentation/viewmodel/transactions_viewmodel.dart';
import 'widgets/category_expense_pie_chart.dart';
import 'widgets/daily_income_expense_chart.dart';
import 'widgets/monthly_spending_comparison_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onBudget});
  final VoidCallback? onBudget;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final TransactionsViewModel _transactionsViewModel;

  // Selected month for category chart
  DateTime _selectedPieChartMonth = DateTime.now();

  @override
  void initState() {
    super.initState();
    _transactionsViewModel = getIt<TransactionsViewModel>();
  }

  bool expanded = false;
  bool trends = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 88),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
            child: Text('This month', style: theme.textTheme.titleLarge),
          ),
          MonthlySpendingComparisonCard(
            transactionsStream: _transactionsViewModel.watchAllTransactions,
            budgetsStream: getIt<BudgetViewModel>().watchBudgetDefinitions,
            onBudget: widget.onBudget,
          ),
          const SizedBox(height: 12),
          CategoryExpensePieChart(
            transactionsViewModel: _transactionsViewModel,
            selectedMonth: _selectedPieChartMonth,
            onMonthChanged: (month) =>
                setState(() => _selectedPieChartMonth = month),
            compact: !expanded,
            onToggle: () => setState(() => expanded = !expanded),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Material(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                leading: Icon(
                  Icons.bar_chart_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('Monthly trends'),
                trailing: Icon(trends ? Icons.expand_less : Icons.expand_more),
                onTap: () => setState(() {
                  trendsLoaded = true;
                  trends = !trends;
                }),
              ),
            ),
          ),
          Visibility(
            visible: trends,
            maintainState: true,
            child: trendsLoaded
                ? DailyIncomeExpenseChart(
                    transactionsViewModel: _transactionsViewModel,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  bool trendsLoaded = false;
}
