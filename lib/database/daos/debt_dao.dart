import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/debt_obligations_table.dart';
import '../tables/debt_repayments_table.dart';

part 'debt_dao.g.dart';

@DriftAccessor(tables: [DebtObligations, DebtRepayments])
class DebtDao extends DatabaseAccessor<AppDatabase> with _$DebtDaoMixin {
  DebtDao(super.db);

  Future<int> insertObligation(DebtObligationsCompanion value) =>
      into(debtObligations).insert(value);

  Future<DebtObligationData?> getByPrincipalTransaction(String transactionId) =>
      (select(
            debtObligations,
          )..where((item) => item.principalTransactionId.equals(transactionId)))
          .getSingleOrNull();

  Future<DebtObligationData?> getObligation(String id) => (select(
    debtObligations,
  )..where((item) => item.id.equals(id))).getSingleOrNull();

  Future<List<DebtObligationData>> getAllObligations() => (select(
    debtObligations,
  )..orderBy([(item) => OrderingTerm.desc(item.createdAt)])).get();

  Stream<List<DebtObligationData>> watchAllObligations() => (select(
    debtObligations,
  )..orderBy([(item) => OrderingTerm.desc(item.createdAt)])).watch();

  Future<int> updateObligation(DebtObligationsCompanion value) => (update(
    debtObligations,
  )..where((item) => item.id.equals(value.id.value))).write(value);

  Future<int> deleteObligation(String id) =>
      (delete(debtObligations)..where((item) => item.id.equals(id))).go();

  Future<int> insertRepayment(DebtRepaymentsCompanion value) =>
      into(debtRepayments).insert(value);

  Future<DebtRepaymentData?> getRepayment(String id) => (select(
    debtRepayments,
  )..where((item) => item.id.equals(id))).getSingleOrNull();

  Future<List<DebtRepaymentData>> getRepayments(String obligationId) =>
      (select(debtRepayments)
            ..where((item) => item.obligationId.equals(obligationId))
            ..orderBy([(item) => OrderingTerm.asc(item.repaymentDate)]))
          .get();

  Future<int> repaymentCount(String obligationId) async {
    final query = selectOnly(debtRepayments)
      ..addColumns([debtRepayments.id.count()])
      ..where(debtRepayments.obligationId.equals(obligationId));
    return (await query.getSingle()).read(debtRepayments.id.count()) ?? 0;
  }

  Future<int> totalRepaid(String obligationId) async {
    final query = selectOnly(debtRepayments)
      ..addColumns([debtRepayments.amount.sum()])
      ..where(debtRepayments.obligationId.equals(obligationId));
    return (await query.getSingle()).read(debtRepayments.amount.sum()) ?? 0;
  }

  Stream<List<DebtRepaymentData>> watchRepayments(String obligationId) =>
      (select(debtRepayments)
            ..where((item) => item.obligationId.equals(obligationId))
            ..orderBy([(item) => OrderingTerm.asc(item.repaymentDate)]))
          .watch();

  Future<int> updateRepayment(DebtRepaymentsCompanion value) => (update(
    debtRepayments,
  )..where((item) => item.id.equals(value.id.value))).write(value);

  Future<int> deleteRepayment(String id) =>
      (delete(debtRepayments)..where((item) => item.id.equals(id))).go();
}
