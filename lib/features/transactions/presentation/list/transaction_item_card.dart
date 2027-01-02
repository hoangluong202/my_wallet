import '../../../../core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../constants/transaction_type.dart';
import '../model/transaction_view_data.dart';
import 'package:intl/intl.dart';

class TransactionItemCard extends StatelessWidget {
  final TransactionViewData transaction;
  final VoidCallback onTap;

  const TransactionItemCard({
    super.key,
    required this.transaction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = TransactionTypeConstants.getStyle(transaction.category.type);
    final time = DateFormat('HH:mm').format(transaction.transactionDate);
    final note = transaction.note?.trim() ?? '';
    final theme = Theme.of(context);
    final amount = Text(
      '${style.amountPrefix}${CurrencyFormatter.formatVNDWithSymbol(transaction.amount)}',
      style: theme.textTheme.titleMedium?.copyWith(
        color: style.amountColor,
        fontFeatures: AppTheme.digits,
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(transaction.category.name, style: theme.textTheme.titleMedium),
        Text(
          '${transaction.wallet.name} · $time',
          style: theme.textTheme.bodySmall,
        ),
        if (note.isNotEmpty)
          Text(
            note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Icon(
                  transaction.category.icon,
                  size: 20,
                  color: style.amountColor,
                  semanticLabel: style.label,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      if (box.maxWidth <
                          300 * MediaQuery.textScalerOf(context).scale(1)) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            info,
                            Align(
                              alignment: Alignment.centerRight,
                              child: amount,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: info),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: amount,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
        ],
      ),
    );
  }
}
