import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';

abstract class DebtRepository {
  Future<void> deleteEmptyOrphans();
  Future<void> deleteObligation(String obligationId);
  Future<void> deleteOrphan(String obligationId);
  Stream<List<DebtObligation>> watchObligations();
  Stream<List<DebtRepayment>> watchRepayments(String obligationId);
  Future<String> addRepayment({
    required String obligationId,
    required String walletId,
    required int amount,
    required DateTime date,
    String? note,
  });
  Future<void> updateRepayment(DebtRepayment repayment);
  Future<void> deleteRepayment(String repaymentId);
}
