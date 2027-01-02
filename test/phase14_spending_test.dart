import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/theme/app_theme.dart';
import 'package:my_wallet/features/auth/presentation/home/widgets/monthly_spending_comparison_card.dart';
import 'package:my_wallet/features/budget/presentation/model/budget_view_data.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/categories/presentation/model/category_view_data.dart';
import 'package:my_wallet/features/transactions/presentation/model/transaction_view_data.dart';
import 'package:my_wallet/features/transactions/presentation/list/transaction_item_card.dart';
import 'package:my_wallet/features/wallets/presentation/model/wallet_view_data.dart';

void main() {
  final now = DateTime(2024, 3, 31);
  TransactionViewData entry(
    int amount, {
    DateTime? date,
    String name = 'Long category name',
    String? note,
    CategoryType type = CategoryType.expense,
    String? parent = 'food',
  }) => TransactionViewData(
    id: 'tx',
    note: note,
    transactionDate: date ?? now,
    amount: amount,
    wallet: WalletViewData.empty(),
    category: CategoryViewData(
      id: 'sub',
      name: name,
      type: type,
      icon: Icons.restaurant,
      color: Colors.blue,
      parentCategoryId: parent,
      createdAt: now,
      updatedAt: now,
    ),
    createdAt: now,
    updatedAt: now,
  );
  final budget = BudgetViewData(
    id: 'b',
    categoryId: 'food',
    categoryName: 'Food',
    categoryIcon: Icons.restaurant,
    categoryColor: Colors.orange,
    categoryType: CategoryType.expense,
    estimatedAmount: 2000000,
    spentAmount: 0,
    startDate: DateTime(2024, 3),
    endDate: now,
    createdAt: now,
    updatedAt: now,
  );
  test('only covered expenses reduce remaining, including direct children', () {
    final result = monthlySpending(
      [
        entry(300000),
        entry(200000, parent: null),
        entry(2000000, type: CategoryType.loan),
        entry(50, date: DateTime(2024, 2, 29, 23, 59, 59, 999, 999)),
      ],
      [budget],
      now,
    );
    expect(result.current, 500000);
    expect(result.limit - result.covered, 1700000);
    expect(result.previous, 50);
  });
  test('same elapsed days exclude scheduled expenses later this month', () {
    final result = monthlySpending(
      [
        entry(2),
        entry(3, date: DateTime(2024, 2, 16)),
        entry(4, date: DateTime(2024, 3, 15, 23)),
      ],
      [budget],
      DateTime(2024, 3, 15),
    );
    expect(result.current, 4);
    expect(result.covered, 4);
    expect(result.previous, 0);
  });
  testWidgets('large currency and text fit a narrow transaction row', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 288,
              child: TransactionItemCard(
                transaction: entry(12345678901),
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('-12.345.678.901 đ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long text keeps amount anchored and notes bounded', (
    tester,
  ) async {
    final name = 'Danh mục chi tiêu gia đình ' * 12;
    final note = 'Ghi chú dài không có khoảng trống\n${'a' * 300}';
    Future<Offset> render(String label, String? description) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SizedBox(
              width: 358,
              child: TransactionItemCard(
                transaction: entry(85000, name: label, note: description),
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return tester.getTopRight(find.text('-85.000 đ'));
    }

    final initial = await render('Food', null);
    expect(await render(name, note), initial);
    expect(tester.widget<Text>(find.text(name)).maxLines, 1);
    expect(tester.widget<Text>(find.text(note)).maxLines, 2);
  });
}
