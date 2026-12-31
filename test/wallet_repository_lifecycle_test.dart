import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/wallets/data/repositories/wallet_repository_impl.dart';
import 'package:my_wallet/features/wallets/domain/wallet.dart';

void main() {
  late AppDatabase database;
  late WalletRepositoryImpl repository;
  final now = DateTime(2026, 1, 1);

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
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
}
