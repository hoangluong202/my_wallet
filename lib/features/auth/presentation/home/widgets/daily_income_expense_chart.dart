import 'package:flutter/material.dart';

import '../../../../categories/domain/category.dart';
import '../../../../transactions/presentation/model/transaction_view_data.dart';
import '../../../../transactions/presentation/viewmodel/transactions_viewmodel.dart';
import '../../../../../core/widgets/list_feedback.dart';
import 'monthly_bars.dart';
import 'category_monthly_chart.dart';
import 'home_card_skeleton.dart';

class DailyIncomeExpenseChart extends StatefulWidget {
  const DailyIncomeExpenseChart({
    super.key,
    required this.transactionsViewModel,
  });

  final TransactionsViewModel transactionsViewModel;

  @override
  State<DailyIncomeExpenseChart> createState() => _ChartCardState();
}

class _ChartCardState extends State<DailyIncomeExpenseChart>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: LiveData<List<TransactionViewData>>(
          label: 'income and expenses',
          load: () => widget.transactionsViewModel.watchAllTransactions(),
          loading: const HomeCardSkeleton(type: HomeCardSkeletonType.barChart),
          builder: (context, transactions) {
            return _MonthlyChart(transactions: transactions);
          },
        ),
      ),
    );
  }
}

class _MonthlyChart extends StatefulWidget {
  const _MonthlyChart({required this.transactions});
  final List<TransactionViewData> transactions;
  @override
  State<_MonthlyChart> createState() => _MonthlyChartState();
}

class _MonthlyChartState extends State<_MonthlyChart> {
  bool byCategory = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          byCategory ? 'Spending by Category' : 'Income & Expense by Month',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Overview')),
            ButtonSegment(value: true, label: Text('By category')),
          ],
          selected: {byCategory},
          onSelectionChanged: (selection) =>
              setState(() => byCategory = selection.single),
        ),
        const SizedBox(height: 12),
        if (byCategory)
          CategoryMonthlyChart(
            transactions: widget.transactions,
            settings: settings,
          )
        else
          overview(),
      ],
    );
  }

  final settings = CategoryChartSettings();

  Widget overview() {
    final transactions = widget.transactions;
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    DateTime? first;
    var last = current;
    final sums = <DateTime, List<int>>{};
    for (final tx in transactions) {
      final month = DateTime(tx.transactionDate.year, tx.transactionDate.month);
      if (first == null || month.isBefore(first)) first = month;
      if (month.isAfter(last)) last = month;
      final pair = sums.putIfAbsent(month, () => [0, 0]);
      if (tx.category.type == CategoryType.income) pair[0] += tx.amount;
      if (tx.category.type == CategoryType.expense) pair[1] += tx.amount;
    }
    final months = [
      for (
        var date = first ?? current;
        !date.isAfter(last);
        date = DateTime(date.year, date.month + 1)
      )
        date,
    ];
    return MonthlyBars(
      months: months,
      labels: const ['Income', 'Expenses'],
      values: [
        for (final month in months) sums[month] ?? [0, 0],
      ],
      colors: [Colors.green.shade600, Colors.red.shade600],
    );
  }
}
