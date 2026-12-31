import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../../domain/category.dart';
import 'categories_viewmodel.dart';

import '../model/category_view_data.dart';
import 'category_tree_card.dart';

class CategoryList extends StatelessWidget {
  final CategoryType type;
  final VoidCallback onAdd;
  final CategoriesViewModel viewModel;
  final ValueChanged<CategoryViewData> onEdit;
  final Future<void> Function(CategoryViewData) onDelete;

  const CategoryList({
    super.key,
    required this.type,
    required this.onAdd,
    required this.viewModel,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return LiveData<List<CategoryViewData>>(
      label: 'categories',
      load: () => viewModel.categoriesStream,
      builder: (context, categories) {
        final items = categories.where((c) => c.type == type).toList();

        return items.isEmpty
            ? ListFeedback(
                icon: Icons.category_outlined,
                title: 'No ${type.name} categories yet',
                message:
                    'Create a category to group your ${type.name} transactions.',
                action: 'Add category',
                onAction: onAdd,
              )
            : _buildCategoriesList(context, items);
      },
    );
  }

  Widget _buildCategoriesList(
    BuildContext context,
    List<CategoryViewData> items,
  ) {
    final parentCategories = items
        .where((c) => c.parentCategoryId == null)
        .toList();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 88),
      itemCount: parentCategories.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final parentCategory = parentCategories[index];
        final childCategories = items
            .where((c) => c.parentCategoryId == parentCategory.id)
            .toList();

        return CategoryTreeCard(
          parent: parentCategory,
          children: childCategories,
          onEdit: onEdit,
          onDelete: onDelete,
        );
      },
    );
  }
}
