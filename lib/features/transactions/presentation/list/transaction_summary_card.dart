import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class TransactionsSummaryCard extends StatelessWidget {
  const TransactionsSummaryCard({
    super.key,
    required this.totalIncome,
    required this.totalExpense,
    required this.borrowed,
    required this.lent,
    required this.count,
  });
  final int totalIncome, totalExpense, borrowed, lent, count;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final net = totalIncome - totalExpense;
    Widget item(String label, int value, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        Text(
          CurrencyFormatter.formatVNDWithSymbol(value),
          style: theme.textTheme.titleMedium?.copyWith(
            color: color,
            fontFeatures: AppTheme.digits,
          ),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 8,
        children: [
          if (totalIncome != 0 || totalExpense != 0) ...[
            item('Income', totalIncome, AppTheme.income),
            item('Expenses', totalExpense, AppTheme.expense),
            item('Net', net, theme.colorScheme.onSurface),
          ] else ...[
            Text('$count ${count == 1 ? "transaction" : "transactions"}'),
            if (borrowed > 0)
              item('Borrowed', borrowed, theme.colorScheme.onSurface),
            if (lent > 0) item('Lent', lent, theme.colorScheme.onSurface),
          ],
        ],
      ),
    );
  }
}
