import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/utils/currency_formatter.dart';
import 'package:flutter/material.dart';

import '../../../../categories/domain/category.dart';
import '../../../../transactions/presentation/model/transaction_view_data.dart';
import '../../../../budget/presentation/model/budget_view_data.dart';
import '../../../../../core/widgets/list_feedback.dart';
import 'home_card_skeleton.dart';

class MonthlySpendingComparisonCard extends StatelessWidget {
  const MonthlySpendingComparisonCard({
    super.key,
    required this.transactionsStream,
    required this.budgetsStream,
    this.onBudget,
  });

  final VoidCallback? onBudget;
  final Stream<List<TransactionViewData>> Function() transactionsStream;
  final Stream<List<BudgetViewData>> Function() budgetsStream;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffedf4ff), Colors.white],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: LiveData<List<TransactionViewData>>(
          label: 'monthly spending',
          load: transactionsStream,
          loading: const _CardLoadingState(),
          builder: (context, transactions) {
            return LiveData<List<BudgetViewData>>(
              label: 'monthly budget',
              load: budgetsStream,
              loading: const _CardLoadingState(),
              builder: (context, budgets) {
                final comparison = monthlySpending(
                  transactions,
                  budgets,
                  DateTime.now(),
                );
                final difference = comparison.current - comparison.previous;
                final isHigher = difference > 0;
                final isEqual = difference == 0;
                final comparisonColor = isEqual
                    ? Theme.of(context).colorScheme.onSurfaceVariant
                    : isHigher
                    ? AppTheme.expense
                    : AppTheme.income;

                final trendIcon = isHigher
                    ? Icons.arrow_upward_rounded
                    : isEqual
                    ? Icons.remove_rounded
                    : Icons.arrow_downward_rounded;

                final monthlyBudget = comparison.limit;
                final hasBudget = monthlyBudget > 0;
                final remaining = monthlyBudget - comparison.covered;
                final isOverBudget = hasBudget && remaining < 0;
                final budgetStatusColor = !hasBudget
                    ? Theme.of(context).colorScheme.onSurfaceVariant
                    : isOverBudget
                    ? AppTheme.expense
                    : AppTheme.income;
                final budgetProgress = hasBudget
                    ? (comparison.covered / monthlyBudget).clamp(0.0, 1.0)
                    : 0.0;
                final budgetPercentage = hasBudget
                    ? (comparison.covered / monthlyBudget * 100).round()
                    : 0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Spent this month',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Through today',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _formatVND(comparison.current),
                      style: AppTheme.amount.copyWith(
                        fontSize: 32,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Icon(trendIcon, color: comparisonColor, size: 16),
                        Text(
                          _formatDifference(difference),
                          style: TextStyle(color: comparisonColor),
                        ),
                        Text(
                          'vs same period last month',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    if (hasBudget) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 12),
                      Text(
                        'Budget · ${_formatVND(monthlyBudget)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: budgetProgress,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE5E7EB),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            budgetStatusColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        children: [
                          Text('$budgetPercentage% used'),
                          Text(
                            '${_formatVND(remaining.abs())} ${isOverBudget ? 'over' : 'remaining'}',
                            style: TextStyle(
                              color: budgetStatusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      Text(
                        'No budget set for this month',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (onBudget != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: onBudget,
                          icon: const Icon(Icons.pie_chart_outline),
                          label: Text(
                            hasBudget ? 'View budget' : 'Plan budget',
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  String _formatDifference(int difference) => difference == 0
      ? _formatVND(0)
      : '${difference > 0 ? '+' : '-'}${_formatVND(difference.abs())}';

  String _formatVND(int amount) =>
      CurrencyFormatter.formatVNDWithSymbol(amount);
}

class _CardLoadingState extends StatelessWidget {
  const _CardLoadingState();

  @override
  Widget build(BuildContext context) {
    return const HomeCardSkeleton(type: HomeCardSkeletonType.spending);
  }
}

({int current, int previous, int limit, int covered}) monthlySpending(
  List<TransactionViewData> transactions,
  List<BudgetViewData> budgets,
  DateTime now,
) {
  final start = DateTime(now.year, now.month);
  final previousStart = DateTime(now.year, now.month - 1);
  final previousDays = DateTime(now.year, now.month, 0).day;
  final previousEnd = DateTime(
    now.year,
    now.month - 1,
    now.day.clamp(1, previousDays) + 1,
  );
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final next = DateTime(now.year, now.month + 1);
  final ids = <String>{};
  int limit = 0, current = 0, previous = 0, covered = 0;
  for (final b in budgets) {
    if (b.startDate.isBefore(next) && !b.endDate.isBefore(start)) {
      ids.add(b.categoryId);
      limit += b.estimatedAmount;
    }
  }
  for (final tx in transactions) {
    final date = tx.transactionDate;
    if (tx.category.type != CategoryType.expense) continue;
    if (!date.isBefore(start) && date.isBefore(tomorrow)) {
      current += tx.amount;
      if (ids.contains(tx.category.id) ||
          ids.contains(tx.category.parentCategoryId)) {
        covered += tx.amount;
      }
    } else if (!date.isBefore(previousStart) && date.isBefore(previousEnd)) {
      previous += tx.amount;
    }
  }
  return (current: current, previous: previous, limit: limit, covered: covered);
}
