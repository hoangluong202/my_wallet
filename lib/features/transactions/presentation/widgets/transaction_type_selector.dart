import 'package:flutter/material.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/constants/category_icons.dart';
import '../../../categories/presentation/helpers/label.dart';

class TransactionTypeSelector extends StatelessWidget {
  final CategoryType selectedType;
  final ValueChanged<CategoryType> onTypeChanged;

  const TransactionTypeSelector({
    super.key,
    required this.selectedType,
    required this.onTypeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final type in CategoryTypeIcons.typeIcons.keys)
          ChoiceChip(
            label: Text(LabelHelper.getCategoryLabel(type)),
            showCheckmark: false,
            selected: selectedType == type,
            onSelected: (_) => onTypeChanged(type),
          ),
      ],
    );
  }
}
