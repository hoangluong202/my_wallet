import 'package:my_wallet/features/wallets/presentation/form/transfer_money_viewmodel.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:my_wallet/features/wallets/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallets/presentation/detail/wallet_detail_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/wallets/data/repositories/wallet_repository_impl.dart';
import 'package:my_wallet/features/wallets/domain/wallet.dart';

void main() {
  late AppDatabase database;
  late WalletRepositoryImpl repository;
  final now = DateTime(2026, 1, 1);

  setUp(() {
    database = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repository = WalletRepositoryImpl(database);
  });

  tearDown(() async => database.close());

  Wallet wallet(String id) => Wallet(
    id: id,
    name: 'Wallet $id',
    balance: 100,
    iconCode: 1,
    createdAt: now,
    updatedAt: now,
  );

  test(
    'transfer validates empty input and reports a failed write before retry',
    () async {
      await repository.createWallet(wallet('source'));
      await repository.createWallet(wallet('target'));
      final vm = TransferMoneyViewModel(walletRepo: repository);
      addTearDown(vm.dispose);
      await vm.loadAvailableWallets('source');
      vm.validateAmount('');
      expect(vm.isFormValid, isFalse);
      vm.amountController.text = '1.000';
      vm.validateAmount(vm.amountController.text);
      expect(vm.amount, 1000);
      await repository.archiveWallet('target');
      await vm.transferMoney(sourceWalletId: 'source');
      expect(vm.isSuccess, isFalse);
      expect(vm.transferError, isNotNull);
      expect((await repository.getWalletById('source'))!.balance, 0);
      await repository.unarchiveWallet('target');
      await vm.transferMoney(sourceWalletId: 'source');
      expect(vm.isSuccess, isTrue);
      expect(vm.transferError, isNull);
      expect((await repository.getWalletById('target'))!.balance, 1000);
    },
  );
  test(
    'archive prevents future transfer and restore makes wallet active',
    () async {
      await repository.createWallet(wallet('source'));
      await repository.createWallet(wallet('target'));
      expect((await repository.getWalletById('target'))!.balance, 0);
      await repository.archiveWallet('target');

      await expectLater(
        repository.transferMoney(
          sourceWalletId: 'source',
          targetWalletId: 'target',
          amount: 10,
        ),
        throwsA(isA<Exception>()),
      );
      expect((await repository.getWalletById('source'))!.balance, 0);

      await repository.unarchiveWallet('target');
      await repository.transferMoney(
        sourceWalletId: 'source',
        targetWalletId: 'target',
        amount: 10,
      );
      expect((await repository.getWalletById('source'))!.balance, -10);
      expect((await repository.getWalletById('target'))!.balance, 10);
    },
  );

  test('balance change is recorded and prevents permanent deletion', () async {
    await repository.createWallet(wallet('main'));
    await repository.updateWallet(
      wallet('main').copyWith(balance: -50),
      adjustmentNote: 'Corrected after cash count',
    );

    final adjustments = await database.balanceAdjustmentDao.getByWallet('main');
    expect(adjustments, hasLength(1));
    expect(adjustments.single.deltaAmount, -50);
    expect(adjustments.single.note, 'Corrected after cash count');
    expect(
      (await repository.watchBalanceAdjustments('main').first).single.note,
      'Corrected after cash count',
    );

    await repository.archiveWallet('main');
    await expectLater(
      repository.deleteWallet('main'),
      throwsA(isA<Exception>()),
    );
  });

  test(
    'only archived wallets with unchanged confirmed balance can be deleted from details',
    () async {
      await repository.createWallet(wallet('main'));
      await expectLater(repository.deleteWallet('main'), throwsException);
      await repository.archiveWallet('main');
      await database.walletDao.updateBalance('main', 125);
      await expectLater(
        repository.deleteWallet('main', expectedBalance: 0),
        throwsException,
      );
      expect((await repository.getWalletById('main'))!.balance, 125);
      await repository.deleteWallet('main', expectedBalance: 125);
      expect(await repository.getWalletById('main'), isNull);
    },
  );

  Future<void> openDetails(WidgetTester tester) async {
    GetIt.I.registerSingleton<WalletRepository>(repository);
    addTearDown(() => GetIt.I.reset());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WalletDetailPage(walletId: 'main'),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('permanent deletion can be cancelled and confirmed', (
    tester,
  ) async {
    await repository.createWallet(wallet('main'));
    await repository.archiveWallet('main');
    await openDetails(tester);
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Delete permanently');
    await tap('Cancel');
    expect(await repository.getWalletById('main'), isNotNull);
    await tap('Delete permanently');
    await tap('Delete');
    expect(find.text('Open'), findsOneWidget);
    expect(await repository.getWalletById('main'), isNull);
  });

  testWidgets(
    'adjusted wallet remains archived with history and an explanation',
    (tester) async {
      await repository.createWallet(wallet('main'));
      await repository.updateWallet(
        wallet('main').copyWith(balance: 50),
        adjustmentNote: 'Count',
      );
      await repository.archiveWallet('main');
      await openDetails(tester);
      await tester.tap(find.text('Delete permanently'));
      await tester.pumpAndSettle();
      expect(find.text('Cannot delete wallet'), findsOneWidget);
      expect(find.textContaining('balance adjustments'), findsOneWidget);
      expect((await repository.getWalletById('main'))!.isArchived, isTrue);
    },
  );
}
