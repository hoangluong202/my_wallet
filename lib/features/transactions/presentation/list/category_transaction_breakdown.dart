import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../model/transaction_view_data.dart';
import 'transaction_item_card.dart';

class CategoryTransactionBreakdown extends StatelessWidget {
  const CategoryTransactionBreakdown({
    super.key,
    required this.categoryName,
    required this.transactions,
    required this.onTransactionTap,
  });

  final String categoryName;
  final List<TransactionViewData> transactions;
  final ValueChanged<TransactionViewData> onTransactionTap;

  @override
  Widget build(BuildContext context) {
    final root = transactions
        .where(
          (item) =>
              item.category.name == categoryName &&
              item.category.parentCategoryId == null,
        )
        .firstOrNull;
    final rootId =
        root?.category.id ??
        transactions
            .where((item) => item.category.parentCategoryId != null)
            .firstOrNull
            ?.category
            .parentCategoryId;
    final direct = transactions
        .where((item) => item.category.id == rootId)
        .toList();
    final childGroups = <String, List<TransactionViewData>>{};
    for (final transaction in transactions) {
      if (transaction.category.parentCategoryId == rootId) {
        childGroups
            .putIfAbsent(transaction.category.id, () => [])
            .add(transaction);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Group(
          title: 'Directly in $categoryName',
          transactions: direct,
          onTransactionTap: onTransactionTap,
        ),
        for (final group in childGroups.values)
          _Group(
            title: group.first.category.name,
            transactions: group,
            onTransactionTap: onTransactionTap,
          ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.transactions,
    required this.onTransactionTap,
  });

  final String title;
  final List<TransactionViewData> transactions;
  final ValueChanged<TransactionViewData> onTransactionTap;

  @override
  Widget build(BuildContext context) {
    final total = transactions.fold<int>(0, (sum, item) => sum + item.amount);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    CurrencyFormatter.formatVNDWithSymbol(total),
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
          if (transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No transactions directly assigned here'),
            )
          else
            for (final transaction in transactions)
              TransactionItemCard(
                transaction: transaction,
                onTap: () => onTransactionTap(transaction),
              ),
        ],
      ),
    );
  }
}
