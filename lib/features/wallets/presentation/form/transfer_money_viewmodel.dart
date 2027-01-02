import 'package:flutter/material.dart';
import 'package:my_wallet/features/wallets/data/repositories/wallet_repository.dart';
import '../../domain/wallet.dart';

class TransferMoneyViewModel extends ChangeNotifier {
  final WalletRepository _walletRepo;

  TransferMoneyViewModel({required WalletRepository walletRepo})
    : _walletRepo = walletRepo;

  final TextEditingController amountController = TextEditingController();

  List<Wallet> _availableWallets = [];
  Wallet? _targetWallet;

  String? _transferError;
  String? get transferError => _transferError;
  String? _errorTo;
  String? _errorAmount;
  bool _isLoading = false;
  bool _isSuccess = false;
  String? _successMessage;

  String? get errorTo => _errorTo;
  String? get errorAmount => _errorAmount;
  bool get isLoading => _isLoading;
  bool get isSuccess => _isSuccess;
  String? get successMessage => _successMessage;

  List<Wallet> get availableWallets => _availableWallets;

  Future<void> loadAvailableWallets(String sourceWalletId) async {
    _isLoading = true;
    _errorTo = null;
    _targetWallet = null;
    if (!_disposed) notifyListeners();

    try {
      _availableWallets = (await _walletRepo.getAllWallets())
          .where((wallet) => !wallet.isArchived)
          .toList();
      _availableWallets.removeWhere((wallet) => wallet.id == sourceWalletId);

      if (_availableWallets.isNotEmpty) {
        _targetWallet = _availableWallets.first;
      }
    } catch (e) {
      _errorTo = 'Could not load wallets. Please try again.';
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> validateTo() async {
    final value = _targetWallet?.id ?? '';
    if (value.isEmpty) {
      _errorTo = 'Please select a target wallet';
    } else {
      _errorTo = null;
    }
    if (!_disposed) notifyListeners();
  }

  Wallet? get target => _targetWallet;
  int get amount =>
      int.tryParse(amountController.text.replaceAll('.', '')) ?? 0;
  void validateAmount(String value) {
    _transferError = null;
    final amount = int.tryParse(value.replaceAll('.', '')) ?? 0;
    if (value.isEmpty) {
      _errorAmount = 'Please enter an amount';
    } else {
      if (amount <= 0) {
        _errorAmount = 'Please enter a valid positive amount';
      } else {
        _errorAmount = null;
      }
    }
    if (!_disposed) notifyListeners();
  }

  bool get isFormValid =>
      _errorTo == null &&
      _errorAmount == null &&
      _targetWallet != null &&
      amount > 0;

  String? get targetWalletId => _targetWallet?.id;

  void onTargetWalletSelected(String walletId) {
    _transferError = null;
    _targetWallet = _availableWallets.firstWhere((w) => w.id == walletId);
    if (!_disposed) notifyListeners();
  }

  Future<void> transferMoney({required String sourceWalletId}) async {
    if (_isLoading || !isFormValid) return;
    _isSuccess = false;
    _successMessage = null;
    _transferError = null;

    _isLoading = true;
    if (!_disposed) notifyListeners();

    try {
      await _walletRepo.transferMoney(
        sourceWalletId: sourceWalletId,
        targetWalletId: _targetWallet!.id,
        amount: amount,
      );
      _isSuccess = true;
      _successMessage = 'Transfer completed successfully';
    } catch (e) {
      _isSuccess = false;
      _successMessage = null;
      _transferError = 'Transfer failed. Check both wallets and try again.';
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    amountController.dispose();
    super.dispose();
  }
}
