import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../model/transaction_view_data.dart';
import '../detail/transaction_details_page.dart';
import 'transaction_item_card.dart';
import '../../../categories/domain/category.dart';
import 'transaction_summary_card.dart';
import 'package:intl/intl.dart';

typedef _DayHeader = ({DateTime date, int netDifference});

class TransactionsTabContent extends StatefulWidget {
  final List<TransactionViewData> transactions;
  final bool isFuture;
  final bool showSummary;

  const TransactionsTabContent({
    super.key,
    required this.transactions,
    this.isFuture = false,
    this.showSummary = true,
  });

  @override
  State<TransactionsTabContent> createState() => _TransactionsTabContentState();
}

class _TransactionsTabContentState extends State<TransactionsTabContent> {
  final List<Object> _rows = [];
  int borrowed = 0, lent = 0;
  int _totalIncome = 0;
  int _totalExpense = 0;

  @override
  void initState() {
    super.initState();
    _groupAndCalculateData();
  }

  @override
  void didUpdateWidget(covariant TransactionsTabContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transactions != widget.transactions ||
        oldWidget.isFuture != widget.isFuture) {
      _groupAndCalculateData();
    }
  }

  void _onTransactionTap(
    BuildContext context,
    TransactionViewData transaction,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            TransactionDetailsPage(transactionId: transaction.id),
      ),
    );
  }

  void _groupAndCalculateData() {
    final sortedList = List<TransactionViewData>.from(widget.transactions);

    sortedList.sort((a, b) {
      if (widget.isFuture) {
        return a.transactionDate.compareTo(b.transactionDate);
      }
      return b.transactionDate.compareTo(a.transactionDate);
    });

    final Map<DateTime, List<TransactionViewData>> groupedMap = {};
    int income = 0;
    int expense = 0;

    for (var tx in sortedList) {
      final dateKey = DateTime(
        tx.transactionDate.year,
        tx.transactionDate.month,
        tx.transactionDate.day,
      );

      groupedMap.putIfAbsent(dateKey, () => []).add(tx);
    }

    _rows.clear();
    borrowed = 0;
    lent = 0;
    for (var entry in groupedMap.entries) {
      int totalIncreased = 0;
      int totalDecreased = 0;

      for (final tx in entry.value) {
        if (tx.category.type == CategoryType.income) {
          totalIncreased += tx.amount;
        } else if (tx.category.type == CategoryType.expense) {
          totalDecreased += tx.amount;
        } else if (tx.category.type == CategoryType.debt) {
          borrowed += tx.amount;
        } else if (tx.category.type == CategoryType.loan) {
          lent += tx.amount;
        }
      }
      income += totalIncreased;
      expense += totalDecreased;

      _rows.add((
        date: entry.key,
        netDifference: totalIncreased - totalDecreased,
      ));
      _rows.addAll(entry.value);
    }
    _totalIncome = income;
    _totalExpense = expense;
  }

  @override
  Widget build(BuildContext context) {
    if (_rows.isEmpty) {
      return _buildEmptyState();
    }

    final hasSummary = widget.showSummary;
    final itemCount = _rows.length + (hasSummary ? 1 : 0);

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        // Sử dụng Widget Custom mới tại đây
        if (hasSummary && index == 0) {
          return TransactionsSummaryCard(
            totalIncome: _totalIncome,
            totalExpense: _totalExpense,
            borrowed: borrowed,
            lent: lent,
            count: widget.transactions.length,
          );
        }

        final dataIndex = hasSummary ? index - 1 : index;
        final row = _rows[dataIndex];
        if (row is TransactionViewData) {
          return TransactionItemCard(
            transaction: row,
            onTap: () => _onTransactionTap(context, row),
          );
        }
        final group = row as _DayHeader;
        final dateString = DateFormat('dd/MM/yyyy').format(group.date);

        return Padding(
          padding: EdgeInsets.only(bottom: 8.0, top: dataIndex == 0 ? 4 : 14),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                dateString,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade700,
                  letterSpacing: 0.5,
                ),
              ),
              if (group.netDifference != 0)
                Text(
                  group.netDifference > 0
                      ? '+${CurrencyFormatter.formatVNDWithSymbol(group.netDifference)}'
                      : CurrencyFormatter.formatVNDWithSymbol(
                          group.netDifference,
                        ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: group.netDifference > 0
                        ? AppTheme.income
                        : AppTheme.expense,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() => ListFeedback(
    icon: Icons.receipt_long_outlined,
    title: widget.isFuture
        ? 'No upcoming transactions'
        : 'No transactions for this month',
    message: widget.isFuture
        ? 'Transactions dated after this month will appear here.'
        : 'Use the + button to record a transaction. Check the date before saving.',
  );
}
