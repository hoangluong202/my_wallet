import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/categories/presentation/model/category_view_data.dart';
import 'package:my_wallet/features/categories/presentation/widgets/hierarchical_category_picker.dart';

void main() {
  testWidgets('can hide child categories without changing the default picker', (
    tester,
  ) async {
    final now = DateTime(2026);
    final categories = [
      CategoryViewData(
        id: 'parent',
        name: 'Parent',
        type: CategoryType.expense,
        icon: Icons.category,
        color: Colors.blue,
        createdAt: now,
        updatedAt: now,
      ),
      CategoryViewData(
        id: 'child',
        name: 'Child',
        type: CategoryType.expense,
        icon: Icons.category,
        color: Colors.blue,
        parentCategoryId: 'parent',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HierarchicalCategoryPicker(
            categories: categories,
            selectedCategoryId: null,
            showTrigger: false,
            showChildren: false,
            onSelected: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Parent'), findsOneWidget);
    expect(find.text('Child'), findsNothing);

    await tester.tap(find.text('Parent'));
    await tester.pumpAndSettle();

    expect(find.text('Child'), findsNothing);
  });

  testWidgets(
    'long parent and child names stay selectable at double text size',
    (tester) async {
      final now = DateTime(2026);
      CategoryViewData option(String id, String? parent) => CategoryViewData(
        id: id,
        name: id * 60,
        type: CategoryType.expense,
        icon: Icons.category,
        color: Colors.blue,
        parentCategoryId: parent,
        createdAt: now,
        updatedAt: now,
      );
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 256,
                child: HierarchicalCategoryPicker(
                  categories: [
                    option('parent', null),
                    option('child', 'parent'),
                  ],
                  selectedCategoryId: null,
                  showTrigger: false,
                  onSelected: (item) => selected = item.id,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('parent' * 60));
      await tester.pumpAndSettle();
      await tester.tap(find.text('child' * 60));
      await tester.pumpAndSettle();
      expect(selected, 'child');
      expect(tester.takeException(), isNull);
    },
  );
}
