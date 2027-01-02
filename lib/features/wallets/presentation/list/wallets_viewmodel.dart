import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/repositories/wallet_repository.dart';
import '../../domain/wallet.dart';
import '../model/wallet_view_data.dart';
import '../../domain/balance_adjustment.dart';

class WalletsViewModel extends ChangeNotifier {
  WalletsViewModel(this._repository);

  final WalletRepository _repository;

  String? _error;
  String? get error => _error;

  Stream<List<WalletViewData>> get walletsStream =>
      _repository.watchAllWallets().map(
        (wallets) =>
            wallets.map((wallet) => WalletViewData.fromDomain(wallet)).toList(),
      );

  Stream<List<WalletViewData>> get recentWallets => walletsStream.map((rows) {
    final active = rows.where((wallet) => !wallet.isArchived).toList()
      ..sort((a, b) {
        final updated = b.updatedAt.compareTo(a.updatedAt);
        if (updated != 0) return updated;
        final created = b.createdAt.compareTo(a.createdAt);
        return created != 0 ? created : a.id.compareTo(b.id);
      });
    return active.take(2).toList();
  });

  Future<List<WalletViewData>> get loadWallets async {
    final wallets = await _repository.getAllWallets();
    return wallets.map((wallet) => WalletViewData.fromDomain(wallet)).toList();
  }

  Stream<WalletViewData?> watchWallet(String walletId) {
    return _repository
        .watchWalletById(walletId)
        .map(
          (wallet) => wallet != null ? WalletViewData.fromDomain(wallet) : null,
        );
  }

  Stream<List<BalanceAdjustment>> watchBalanceAdjustments(String walletId) =>
      _repository.watchBalanceAdjustments(walletId);

  Stream<int> get totalBalanceStream => walletsStream.map(
    (wallets) => wallets.fold(0, (sum, wallet) => sum + wallet.balance),
  );

  Stream<int> get walletsCountStream =>
      walletsStream.map((wallets) => wallets.length);

  void _handleError(Object e) {
    _error = e.toString();
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<void> addWallet(Wallet wallet) async {
    try {
      await _repository.createWallet(wallet);
      clearError();
    } catch (e) {
      _handleError(e);
      rethrow;
    }
  }

  Future<void> updateWallet(Wallet wallet) async {
    try {
      await _repository.updateWallet(wallet);
      clearError();
    } catch (e) {
      _handleError(e);
      rethrow;
    }
  }

  Future<String?> deletionBlockReason(String id) =>
      _repository.deletionBlockReason(id);

  Future<void> deleteWallet(String walletId, {int? expectedBalance}) async {
    try {
      await _repository.deleteWallet(
        walletId,
        expectedBalance: expectedBalance,
      );
      clearError();
    } catch (e) {
      _handleError(e);
      rethrow;
    }
  }

  Future<void> archiveWallet(String walletId) async {
    await _repository.archiveWallet(walletId);
  }

  Future<void> unarchiveWallet(String walletId) async {
    await _repository.unarchiveWallet(walletId);
  }
}
