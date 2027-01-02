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
    final date = transaction.transactionDate;
    final wallet = transaction.wallet.name;
    // Older date-only entries were saved at midnight.
    final subtitle = date.hour == 0 && date.minute == 0
        ? wallet
        : "$wallet · ${DateFormat('HH:mm').format(date)}";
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
        const SizedBox(height: 3),
        Text(subtitle, style: theme.textTheme.bodySmall),
        if (note.isNotEmpty)
          Text(
            note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
    final tint = transaction.category.color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: .65),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 21,
                  backgroundColor: tint.withValues(alpha: .12),
                  child: Icon(
                    transaction.category.icon,
                    color: tint,
                    size: 23,
                    semanticLabel: style.label,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      if (box.maxWidth <
                          235 * MediaQuery.textScalerOf(context).scale(1)) {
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
        ),
      ),
    );
  }
}
