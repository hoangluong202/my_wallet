import 'package:flutter/material.dart';

class CategoryExpenseListItem extends StatelessWidget {
  const CategoryExpenseListItem({
    super.key,
    required this.rank,
    required this.name,
    required this.amountLabel,
    required this.percentage,
    required this.color,
    required this.onTap,
  });

  final int rank;
  final String name;
  final String amountLabel;
  final double percentage;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${percentage.toStringAsFixed(1)}%',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  FractionallySizedBox(
                    widthFactor: .4,
                    child: LinearProgressIndicator(
                      semanticsLabel: 'Rank $rank',
                      value: (percentage / 100).clamp(0, 1),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                      color: color,
                      backgroundColor: color.withValues(alpha: .14),
                    ),
                  ),
                  Text(amountLabel, style: theme.textTheme.titleSmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
