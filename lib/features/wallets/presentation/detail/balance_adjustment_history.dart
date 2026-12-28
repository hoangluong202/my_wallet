import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/balance_adjustment.dart';

class BalanceAdjustmentHistory extends StatelessWidget {
  const BalanceAdjustmentHistory({super.key, required this.adjustments});

  final List<BalanceAdjustment> adjustments;

  @override
  Widget build(BuildContext context) {
    if (adjustments.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Balance adjustments',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final item in adjustments)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${item.deltaAmount > 0 ? '+' : ''}${CurrencyFormatter.formatVNDWithSymbol(item.deltaAmount)}',
                ),
                subtitle: Text(
                  [
                    '${item.createdAt.year}-${item.createdAt.month.toString().padLeft(2, '0')}-${item.createdAt.day.toString().padLeft(2, '0')}',
                    if (item.note?.isNotEmpty == true) item.note!,
                  ].join(' · '),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
