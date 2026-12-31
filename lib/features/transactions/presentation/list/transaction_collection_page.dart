import 'package:flutter/material.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../detail/transaction_details_page.dart';
import '../model/transaction_view_data.dart';
import 'transaction_date_groups.dart';
import 'category_transaction_breakdown.dart';

class TransactionCollectionPage extends StatelessWidget {
  const TransactionCollectionPage({
    super.key,
    required this.title,
    required this.categoryName,
    required this.categoryIcon,
    required this.categoryColor,
    required this.startDate,
    required this.endDate,
    required this.transactionsStream,
    this.groupByCategory = false,
  });

  final String title;
  final String categoryName;
  final IconData categoryIcon;
  final Color categoryColor;
  final DateTime startDate;
  final DateTime endDate;
  final Stream<List<TransactionViewData>> Function() transactionsStream;
  final bool groupByCategory;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              title: title,
              categoryName: categoryName,
              categoryIcon: categoryIcon,
              categoryColor: categoryColor,
              startDate: startDate,
              endDate: endDate,
            ),
            Expanded(
              child: LiveData<List<TransactionViewData>>(
                label: 'transactions',
                load: transactionsStream,
                builder: (context, transactions) {
                  if (transactions.isEmpty) {
                    return ListFeedback(
                      icon: Icons.receipt_long_outlined,
                      title: 'No transactions',
                      message:
                          'No transactions for "$categoryName" from ${DateFormatter.formatDate(startDate)} to ${DateFormatter.formatDate(endDate)}.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    children: [
                      if (groupByCategory)
                        CategoryTransactionBreakdown(
                          categoryName: categoryName,
                          transactions: transactions,
                          onTransactionTap: _openTransaction(context),
                        )
                      else
                        TransactionDateGroups(
                          transactions: transactions,
                          onTransactionTap: _openTransaction(context),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  ValueChanged<TransactionViewData> _openTransaction(BuildContext context) =>
      (transaction) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TransactionDetailsPage(transactionId: transaction.id),
        ),
      );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.categoryName,
    required this.categoryIcon,
    required this.categoryColor,
    required this.startDate,
    required this.endDate,
  });

  final String title;
  final String categoryName;
  final IconData categoryIcon;
  final Color categoryColor;
  final DateTime startDate;
  final DateTime endDate;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    padding: const EdgeInsets.fromLTRB(8, 4, 24, 16),
    child: Column(
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              Flexible(
                child: _CategoryChip(
                  name: categoryName,
                  icon: categoryIcon,
                  color: categoryColor,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _InfoChip(
                  label: DateFormatter.formatDateRange(startDate, endDate),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.name,
    required this.icon,
    required this.color,
  });

  final String name;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.grey.shade100,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        color: Colors.grey.shade700,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}
