import 'package:flutter/material.dart';

import '../../../../../core/utils/currency_formatter.dart';
import '../../model/budget_view_data.dart';

class MonthlySummaryCard extends StatelessWidget {
  const MonthlySummaryCard({super.key, required this.budgets});

  final List<BudgetViewData> budgets;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final totalEstimated = budgets.fold<int>(
      0,
      (sum, budget) => sum + budget.estimatedAmount,
    );
    final totalSpent = budgets.fold<int>(
      0,
      (sum, budget) => sum + budget.spentAmount,
    );
    final remaining = totalEstimated - totalSpent;
    final isOverBudget = totalSpent > totalEstimated;
    final progress = totalEstimated > 0
        ? (totalSpent / totalEstimated).clamp(0.0, 1.0)
        : 0.0;

    if (budgets.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No budget this month', textAlign: TextAlign.center),
      );
    }
    final money = CurrencyFormatter.formatVNDWithSymbol;
    final over = budgets.where((b) => b.isOverBudget).length;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isOverBudget ? colorScheme.error : colorScheme.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(isOverBudget ? 'Over budget' : 'Remaining this month'),
            const SizedBox(height: 4),
            Text(
              money(remaining.abs()),
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress,
              semanticsLabel: 'Monthly budget used',
              color: Colors.white,
              backgroundColor: Colors.white30,
              borderRadius: BorderRadius.circular(5),
              minHeight: 6,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 6,
              children: [
                Text('Spent ${money(totalSpent)}'),
                Text('Limit ${money(totalEstimated)}'),
              ],
            ),
            if (over > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('$over of ${budgets.length} over limit'),
              ),
          ],
        ),
      ),
    );
  }
}
