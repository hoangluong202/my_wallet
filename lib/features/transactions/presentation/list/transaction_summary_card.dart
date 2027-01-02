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
    final flows = totalIncome != 0 || totalExpense != 0;
    Widget item(String label, int value, bool incoming) {
      final color = incoming ? AppTheme.income : AppTheme.expense;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              CircleAvatar(
                radius: 10,
                backgroundColor: color.withValues(alpha: .1),
                child: Icon(
                  incoming
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,
                  color: color,
                  size: 14,
                ),
              ),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            CurrencyFormatter.formatVNDWithSymbol(value),
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: AppTheme.digits,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x090f2858),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              gradient: LinearGradient(
                colors: [Color(0xff19449b), Color(0xff3866cc)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    if (flows)
                      const Text(
                        'Net income',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    Text(
                      '$count ${count == 1 ? "transaction" : "transactions"}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
                if (flows) ...[
                  const SizedBox(height: 4),
                  Text(
                    CurrencyFormatter.formatVNDWithSymbol(net),
                    style: AppTheme.amount.copyWith(color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, box) {
                final metrics = [
                  if (flows) ...[
                    item('Income', totalIncome, true),
                    item('Expenses', totalExpense, false),
                  ] else ...[
                    if (borrowed > 0) item('Borrowed', borrowed, true),
                    if (lent > 0) item('Lent', lent, false),
                  ],
                ];
                if (metrics.length != 2 ||
                    box.maxWidth <
                        285 * MediaQuery.textScalerOf(context).scale(1)) {
                  return Wrap(spacing: 24, runSpacing: 12, children: metrics);
                }
                return Row(
                  children: [
                    Expanded(child: metrics.first),
                    const SizedBox(
                      height: 40,
                      child: VerticalDivider(width: 32),
                    ),
                    Expanded(child: metrics.last),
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
