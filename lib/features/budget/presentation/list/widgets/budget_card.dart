import 'package:flutter/material.dart';

import '../../../../../core/utils/currency_formatter.dart';

import '../../model/budget_view_data.dart';

class BudgetCard extends StatelessWidget {
  const BudgetCard({super.key, required this.budget, required this.onTap});

  final BudgetViewData budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final color = budget.isOverBudget ? colorScheme.error : colorScheme.primary;
    final money = CurrencyFormatter.formatVNDWithSymbol;
    final status = budget.isOverBudget ? 'over' : 'left';
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: budget.categoryColor.withValues(
                      alpha: .12,
                    ),
                    child: Icon(
                      budget.categoryIcon,
                      color: budget.categoryColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Text(
                          budget.categoryName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${money(budget.remainingAmount.abs())} $status',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                semanticsLabel: '${budget.categoryName} budget used',
                value: budget.progress,
                color: color,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                'Spent ${money(budget.spentAmount)} of ${money(budget.estimatedAmount)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
