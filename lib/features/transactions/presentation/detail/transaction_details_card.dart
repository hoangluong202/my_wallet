import 'package:flutter/material.dart';
import '../model/transaction_view_data.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../constants/transaction_type.dart';

class TransactionDetailsCard extends StatelessWidget {
  final TransactionViewData transaction;

  const TransactionDetailsCard(this.transaction, {super.key});

  static const double _spacing = 16.0;
  static const double _padding = 20.0;
  static const double _borderRadius = 16.0;

  @override
  Widget build(BuildContext context) {
    final style = TransactionTypeConstants.getStyle(transaction.category.type);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: _spacing, vertical: 12),
      child: _buildCard(context, style),
    );
  }

  Widget _buildCard(BuildContext context, TransactionTypeStyle style) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_borderRadius),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: [_buildHeader(style), _buildDetails()]),
    );
  }

  Widget _buildHeader(TransactionTypeStyle style) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(_padding),
    decoration: BoxDecoration(
      color: style.bgColor,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(_borderRadius),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          style.label,
          style: TextStyle(
            color: style.amountColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${style.amountPrefix}${CurrencyFormatter.formatVNDWithSymbol(transaction.amount)}',
          style: TextStyle(
            color: style.amountColor,
            fontWeight: FontWeight.bold,
            fontSize: 28,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
  Widget _buildDetails() {
    return Padding(
      padding: const EdgeInsets.all(_padding),
      child: Column(
        children: [
          _buildInfoRow(
            icon: Icons.category_outlined,
            label: 'Category',
            value: transaction.category.name,
            isMultiline: true,
            iconColor: Colors.purple,
          ),
          const Divider(height: 24),
          _buildInfoRow(
            icon: Icons.calendar_today_outlined,
            label: 'Date',
            value: DateFormatter.formatDate(transaction.transactionDate),
            iconColor: Colors.blue,
          ),
          const Divider(height: 24),
          _buildInfoRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Wallet',
            value: transaction.wallet.name,
            iconColor: Colors.orange,
          ),
          const Divider(height: 24),
          _buildInfoRow(
            icon: Icons.notes_outlined,
            label: 'Note',
            value: transaction.note ?? 'No note',
            iconColor: Colors.teal,
            isMultiline: true,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color iconColor,
    bool isMultiline = false,
  }) {
    return Row(
      crossAxisAlignment: isMultiline
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
