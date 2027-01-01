import 'package:drift/drift.dart';
import '../../../../database/app_database.dart';
import '../../domain/wallet.dart';
import 'wallet_repository.dart';
import '../models/wallet_model.dart';
import 'package:uuid/uuid.dart';
import '../../domain/balance_adjustment.dart';

class WalletRepositoryImpl implements WalletRepository {
  final AppDatabase _database;

  WalletRepositoryImpl(this._database);

  @override
  Future<List<Wallet>> getAllWallets() async {
    try {
      final walletDataList = await _database.walletDao.getAllWallets();
      return WalletModel.toEntityList(walletDataList).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    } catch (e) {
      throw Exception('Failed to get wallets: $e');
    }
  }

  @override
  Stream<List<Wallet>> watchAllWallets() {
    try {
      return _database.walletDao.watchAllWallets().map(
        WalletModel.toEntityList,
      );
    } catch (e) {
      throw Exception('Failed to watch wallets: $e');
    }
  }

  @override
  Future<Wallet?> getWalletById(String id) async {
    try {
      final walletData = await _database.walletDao.getWalletById(id);
      return walletData != null ? WalletModel.toEntity(walletData) : null;
    } catch (e) {
      throw Exception('Failed to get wallet: $e');
    }
  }

  @override
  Stream<Wallet?> watchWalletById(String id) {
    try {
      return _database.walletDao
          .watchWalletById(id)
          .map(
            (walletData) =>
                walletData != null ? WalletModel.toEntity(walletData) : null,
          );
    } catch (e) {
      throw Exception('Failed to watch wallet: $e');
    }
  }

  @override
  Stream<List<BalanceAdjustment>> watchBalanceAdjustments(String walletId) =>
      _database.balanceAdjustmentDao
          .watchByWallet(walletId)
          .map(
            (items) => items
                .map(
                  (item) => BalanceAdjustment(
                    id: item.id,
                    walletId: item.walletId,
                    deltaAmount: item.deltaAmount,
                    note: item.note,
                    createdAt: item.createdAt,
                  ),
                )
                .toList(),
          );

  @override
  Future<String> createWallet(Wallet wallet) async {
    try {
      await _database.walletDao.insertWallet(
        WalletModel.toCompanion(wallet.copyWith(balance: 0)),
      );
      return wallet.id;
    } catch (e) {
      throw Exception('Failed to create wallet: $e');
    }
  }

  @override
  Future<void> updateWallet(Wallet wallet, {String? adjustmentNote}) async {
    try {
      await _database.transaction(() async {
        final existing = await _database.walletDao.getWalletById(wallet.id);
        if (existing == null) throw StateError('Wallet not found');
        final delta = wallet.balance - existing.balance;
        if (delta != 0) {
          await _database.balanceAdjustmentDao.insertAdjustment(
            BalanceAdjustmentsCompanion.insert(
              id: const Uuid().v4(),
              walletId: wallet.id,
              deltaAmount: delta,
              note: Value(
                adjustmentNote?.trim().isNotEmpty == true
                    ? adjustmentNote!.trim()
                    : null,
              ),
              createdAt: DateTime.now(),
            ),
          );
        }
        await _database.walletDao.updateWallet(WalletModel.toCompanion(wallet));
      });
    } catch (e) {
      throw Exception('Failed to update wallet: $e');
    }
  }

  @override
  Future<String?> deletionBlockReason(String id) async {
    final wallet = await _database.walletDao.getWalletById(id);
    if (wallet == null) return 'Wallet not found.';
    if (!wallet.isArchived) return 'Archive this wallet before deleting it.';
    if (await _database.walletDao.countTransactions(id) > 0) {
      return 'This wallet has transactions. Keep it archived to preserve your history.';
    }
    if (await _database.balanceAdjustmentDao.countForWallet(id) > 0) {
      return 'This wallet has balance adjustments. Keep it archived to preserve your history.';
    }
    if (await _database.debtDao.hasRepaymentsForWallet(id)) {
      return 'This wallet has repayment records. Keep it archived to preserve your history.';
    }
    return null;
  }

  @override
  Future<void> deleteWallet(String id, {int? expectedBalance}) async {
    await _database.transaction(() async {
      // Recheck after confirmation, inside the same transaction as the delete.
      final reason = await deletionBlockReason(id);
      if (reason != null) throw Exception(reason);
      if (expectedBalance != null &&
          (await _database.walletDao.getWalletById(id))?.balance !=
              expectedBalance) {
        throw Exception(
          'Wallet balance changed. Review the wallet and try again.',
        );
      }
      if (await _database.walletDao.deleteWallet(id) != 1) {
        throw Exception('Wallet not found.');
      }
    });
  }

  @override
  Future<void> archiveWallet(String id) async {
    final wallet = await _database.walletDao.getWalletById(id);
    if (wallet == null) throw StateError('Wallet not found');
    await _database.walletDao.setArchived(id, true);
  }

  @override
  Future<void> unarchiveWallet(String id) async {
    final wallet = await _database.walletDao.getWalletById(id);
    if (wallet == null) throw StateError('Wallet not found');
    await _database.walletDao.setArchived(id, false);
  }

  @override
  Future<void> transferMoney({
    required String sourceWalletId,
    required String targetWalletId,
    required int amount,
  }) async {
    try {
      if (amount <= 0) {
        throw ArgumentError.value(amount, 'amount', 'Must be greater than 0');
      }
      if (sourceWalletId == targetWalletId) {
        throw ArgumentError('Source and target wallets must be different');
      }
      await _database.transaction(() async {
        // Deduct amount from source wallet
        final sourceWalletData = await _database.walletDao.getWalletById(
          sourceWalletId,
        );
        if (sourceWalletData == null) {
          throw Exception('Source wallet not found');
        }
        if (sourceWalletData.isArchived) {
          throw StateError('An archived wallet cannot be used for transfers');
        }
        final updatedSourceBalance = sourceWalletData.balance - amount;

        await _database.walletDao.updateWallet(
          WalletModel.toCompanion(
            WalletModel.toEntity(
              sourceWalletData,
            ).copyWith(balance: updatedSourceBalance),
          ),
        );
        // Add amount to target wallet
        final targetWalletData = await _database.walletDao.getWalletById(
          targetWalletId,
        );
        if (targetWalletData == null) {
          throw Exception('Target wallet not found');
        }
        if (targetWalletData.isArchived) {
          throw StateError('An archived wallet cannot be used for transfers');
        }
        final updatedTargetBalance = targetWalletData.balance + amount;
        await _database.walletDao.updateWallet(
          WalletModel.toCompanion(
            WalletModel.toEntity(
              targetWalletData,
            ).copyWith(balance: updatedTargetBalance),
          ),
        );
      });
    } catch (e) {
      throw Exception('Failed to transfer money: $e');
    }
  }
}
