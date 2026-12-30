import 'package:flutter/material.dart';
import '../../data/repositories/debt_repository.dart';
import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';

class DebtLoansViewModel extends ChangeNotifier {
  DebtLoansViewModel(this._repository);
  final DebtRepository _repository;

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
    required int amount,
    String? note,
  }) async {
    final walletId = obligation.walletId;
    if (walletId == null || obligation.missingLink != null) {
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
