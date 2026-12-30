import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/debt_obligations_table.dart';
import '../tables/debt_repayments_table.dart';

part 'debt_dao.g.dart';

typedef DebtSummary = ({
  DebtObligationData obligation,
  bool hasTransaction,
  String? walletId,
  String? walletName,
  String? categoryType,
  int? transactionAmount,
  DateTime? transactionDate,
  String? note,
  bool missingPaymentWallet,
  int repaid,
});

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

  // Preserve incomplete records and observe changes to all linked rows,
  // including repayments that do not update the obligation itself.
  Selectable<DebtSummary> summaries({String? obligationId}) {
    final categories = attachedDatabase.categories;
    final total = debtRepayments.amount.sum();
    final paymentWallet = alias(wallets, 'payment_wallet');
    final paymentCount = debtRepayments.id.count();
    final walletCount = paymentWallet.id.count();
    final query =
        select(debtObligations).join([
            leftOuterJoin(
              transactions,
              transactions.id.equalsExp(debtObligations.principalTransactionId),
              useColumns: false,
            ),
            leftOuterJoin(
              wallets,
              wallets.id.equalsExp(transactions.walletId),
              useColumns: false,
            ),
            leftOuterJoin(
              categories,
              categories.id.equalsExp(transactions.categoryId),
              useColumns: false,
            ),
            leftOuterJoin(
              debtRepayments,
              debtRepayments.obligationId.equalsExp(debtObligations.id),
              useColumns: false,
            ),
            leftOuterJoin(
              paymentWallet,
              paymentWallet.id.equalsExp(debtRepayments.walletId),
              useColumns: false,
            ),
          ])
          ..addColumns([
            transactions.id,
            transactions.amount,
            transactions.transactionDate,
            transactions.note,
            wallets.id,
            wallets.name,
            categories.type,
            total,
            paymentCount,
            walletCount,
          ])
          ..groupBy([debtObligations.id])
          ..orderBy([
            OrderingTerm.desc(
              coalesce([
                transactions.transactionDate,
                debtObligations.createdAt,
              ]),
            ),
            OrderingTerm.asc(debtObligations.id),
          ]);
    if (obligationId != null) {
      query.where(debtObligations.id.equals(obligationId));
    }
    return query.map(
      (row) => (
        obligation: row.readTable(debtObligations),
        hasTransaction: row.read(transactions.id) != null,
        walletId: row.read(wallets.id),
        walletName: row.read(wallets.name),
        categoryType: row.read(categories.type),
        transactionAmount: row.read(transactions.amount),
        transactionDate: row.read(transactions.transactionDate),
        note: row.read(transactions.note),
        missingPaymentWallet: row.read(paymentCount) != row.read(walletCount),
        repaid: row.read(total) ?? 0,
      ),
    );
  }

  Future<int> updateObligation(DebtObligationsCompanion value) => (update(
    debtObligations,
  )..where((item) => item.id.equals(value.id.value))).write(value);

  Future<int> deleteObligation(String id) =>
      (delete(debtObligations)..where((item) => item.id.equals(id))).go();

  // Only remove empty remnants of deleted transactions. A missing wallet
  // or category does not imply that the transaction itself was deleted.
  Future<int> deleteEmptyOrphans() {
    final principals = selectOnly(transactions)..addColumns([transactions.id]);
    final paid = selectOnly(debtRepayments)
      ..addColumns([debtRepayments.obligationId]);
    return (delete(debtObligations)..where(
          (item) =>
              item.principalTransactionId.isNotInQuery(principals) &
              item.id.isNotInQuery(paid),
        ))
        .go();
  }

  Future<int> deleteRepaymentsForObligation(String id) => (delete(
    debtRepayments,
  )..where((row) => row.obligationId.equals(id))).go();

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

  Future<bool> hasRepaymentsForWallet(String walletId) async =>
      await (select(debtRepayments)
            ..where((item) => item.walletId.equals(walletId))
            ..limit(1))
          .getSingleOrNull() !=
      null;

  Stream<List<({DebtRepaymentData payment, String? walletName})>>
  watchRepayments(String obligationId) {
    final query =
        select(debtRepayments).join([
            leftOuterJoin(
              wallets,
              wallets.id.equalsExp(debtRepayments.walletId),
              useColumns: false,
            ),
          ])
          ..addColumns([wallets.name])
          ..where(debtRepayments.obligationId.equals(obligationId))
          ..orderBy([
            OrderingTerm.desc(debtRepayments.repaymentDate),
            OrderingTerm.desc(debtRepayments.rowId),
          ]);
    return query
        .map(
          (row) => (
            payment: row.readTable(debtRepayments),
            walletName: row.read(wallets.name),
          ),
        )
        .watch();
  }

  Future<int> updateRepayment(DebtRepaymentsCompanion value) => (update(
    debtRepayments,
  )..where((item) => item.id.equals(value.id.value))).write(value);

  Future<int> deleteRepayment(String id) =>
      (delete(debtRepayments)..where((item) => item.id.equals(id))).go();
}
