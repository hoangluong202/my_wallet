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
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final columns =
            box.maxWidth < 275 * MediaQuery.textScalerOf(context).scale(1)
            ? 2
            : 4;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in CategoryTypeIcons.typeIcons.entries)
              SizedBox(
                width: (box.maxWidth - 6 * (columns - 1)) / columns,
                child: Semantics(
                  button: true,
                  selected: selectedType == entry.key,
                  child: Material(
                    color: selectedType == entry.key
                        ? scheme.primary
                        : scheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onTypeChanged(entry.key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          children: [
                            Icon(
                              entry.value.icon,
                              color: selectedType == entry.key
                                  ? scheme.onPrimary
                                  : entry.value.color,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              LabelHelper.getCategoryLabel(entry.key),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selectedType == entry.key
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
