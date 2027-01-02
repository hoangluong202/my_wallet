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
    final amountLabel =
        '${style.amountPrefix}${CurrencyFormatter.formatVNDWithSymbol(transaction.amount)}';
    final amountStyle = theme.textTheme.titleMedium?.copyWith(
      color: style.amountColor,
      fontFeatures: AppTheme.digits,
    );
    final amount = Text(
      amountLabel,
      textAlign: TextAlign.end,
      style: amountStyle,
    );
    final title = Text(
      transaction.category.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium,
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
              crossAxisAlignment: CrossAxisAlignment.start,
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
                      final scaler = MediaQuery.textScalerOf(context);
                      final width = TextPainter.computeWidth(
                        text: TextSpan(
                          text: amountLabel,
                          style: DefaultTextStyle.of(
                            context,
                          ).style.merge(amountStyle),
                        ),
                        textDirection: Directionality.of(context),
                        textScaler: scaler,
                      );
                      // Keep space for the category even when the amount is large.
                      final stacked =
                          width.ceil() + 8 + scaler.scale(88) > box.maxWidth;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (stacked)
                            title
                          else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: title),
                                const SizedBox(width: 8),
                                amount,
                              ],
                            ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          if (stacked) amount,
                          if (note.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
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
