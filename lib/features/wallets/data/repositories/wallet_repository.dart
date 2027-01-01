import '../../domain/wallet.dart';
import '../../domain/balance_adjustment.dart';

abstract class WalletRepository {
  Future<List<Wallet>> getAllWallets();
  Stream<List<Wallet>> watchAllWallets();
  Future<Wallet?> getWalletById(String id);
  Stream<Wallet?> watchWalletById(String id);
  Stream<List<BalanceAdjustment>> watchBalanceAdjustments(String walletId);
  Future<String> createWallet(Wallet wallet);
  Future<void> updateWallet(Wallet wallet, {String? adjustmentNote});
  Future<void> archiveWallet(String id);
  Future<void> unarchiveWallet(String id);
  Future<String?> deletionBlockReason(String id);
  Future<void> deleteWallet(String id, {int? expectedBalance});
  Future<void> transferMoney({
    required String sourceWalletId,
    required String targetWalletId,
    required int amount,
  });
}
