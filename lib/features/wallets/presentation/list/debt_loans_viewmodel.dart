import 'package:flutter/material.dart';
import '../../data/repositories/debt_repository.dart';
import '../../data/repositories/wallet_repository.dart';
import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';
import '../model/wallet_view_data.dart';

class DebtLoansViewModel extends ChangeNotifier {
  DebtLoansViewModel(this._repository, this._walletRepository);
  final DebtRepository _repository;
  final WalletRepository _walletRepository;

  Stream<List<WalletViewData>> paymentWallets({String? existingWalletId}) =>
      _walletRepository.watchAllWallets().map(
        (wallets) => wallets
            .where(
              (wallet) => !wallet.isArchived || wallet.id == existingWalletId,
            )
            .map(WalletViewData.fromDomain)
            .toList(),
      );

  Stream<List<DebtObligation>> loadObligations() async* {
    await _repository.deleteEmptyOrphans();
    yield* _repository.watchObligations();
  }

  Future<void> deleteObligation(String id) => _repository.deleteObligation(id);

  Future<void> deleteOrphan(String id) => _repository.deleteOrphan(id);

  Stream<List<DebtRepayment>> repayments(String id) =>
      _repository.watchRepayments(id);

  Future<void> addRepayment({
    required DebtObligation obligation,
    required String walletId,
    required int amount,
    String? note,
  }) async {
    if (obligation.walletId == null || obligation.missingLink != null) {
      throw StateError('This incomplete debt or loan is read-only');
    }
    await _repository.addRepayment(
      obligationId: obligation.id,
      walletId: walletId,
      amount: amount,
      date: DateTime.now(),
      note: note,
    );
  }

  Future<void> updateRepayment(DebtRepayment repayment) =>
      _repository.updateRepayment(repayment);

  Future<void> deleteRepayment(String id) => _repository.deleteRepayment(id);
}
