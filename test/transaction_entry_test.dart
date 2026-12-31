import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/transactions/presentation/form/transaction_form_state.dart';
import 'package:my_wallet/features/transactions/presentation/widgets/wallet_section.dart';
import 'package:my_wallet/features/wallets/presentation/model/wallet_view_data.dart';

void main() {
  test(
    'changing to a type without categories clears the previous selection',
    () {
      final state = TransactionFormState.initial().copyWith(
        amount: '1.000',
        selectedCategoryId: 'food',
        selectedWalletId: 'cash',
      );
      expect(state.isValid, isTrue);
      final changed = state.copyWith(selectedType: CategoryType.loan);
      expect(changed.selectedCategoryId, isNull);
      expect(changed.isValid, isFalse);
      expect(changed.copyWith(selectedCategoryId: 'loan').isValid, isTrue);
    },
  );

  WalletViewData wallet(String name, {bool archived = true}) => WalletViewData(
    id: name,
    name: name,
    balance: 0,
    isArchived: archived,
    icon: Icons.wallet,
    color: Colors.blue,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  for (final editing in [false, true]) {
    testWidgets(
      'wallet picker excludes unrelated archived wallets (editing=$editing)',
      (tester) async {
        String? selected;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WalletSection(
                wallets: [
                  wallet('Cash', archived: false),
                  wallet('Original'),
                  wallet('Hidden'),
                ],
                originalWalletId: editing ? 'Original' : null,
                selectedWalletId: editing ? 'Original' : null,
                onSelected: (id) => selected = id,
              ),
            ),
          ),
        );
        await tester.tap(find.text(editing ? 'Original' : 'Select a wallet'));
        await tester.pumpAndSettle();
        expect(find.text('Hidden'), findsNothing);
        expect(find.text('Original'), editing ? findsWidgets : findsNothing);
        await tester.tap(find.text('Cash'));
        await tester.pumpAndSettle();
        expect(selected, 'Cash');
      },
    );
  }
}
