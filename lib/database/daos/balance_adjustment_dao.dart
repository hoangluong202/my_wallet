import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/balance_adjustments_table.dart';

part 'balance_adjustment_dao.g.dart';

@DriftAccessor(tables: [BalanceAdjustments])
class BalanceAdjustmentDao extends DatabaseAccessor<AppDatabase>
    with _$BalanceAdjustmentDaoMixin {
  BalanceAdjustmentDao(super.db);

  Future<int> insertAdjustment(BalanceAdjustmentsCompanion adjustment) =>
      into(balanceAdjustments).insert(adjustment);

  Future<List<BalanceAdjustmentData>> getByWallet(String walletId) =>
      (select(balanceAdjustments)
            ..where((item) => item.walletId.equals(walletId))
            ..orderBy([(item) => OrderingTerm.desc(item.createdAt)]))
          .get();

  Stream<List<BalanceAdjustmentData>> watchByWallet(String walletId) =>
      (select(balanceAdjustments)
            ..where((item) => item.walletId.equals(walletId))
            ..orderBy([(item) => OrderingTerm.desc(item.createdAt)]))
          .watch();

  Future<int> countForWallet(String walletId) async {
    final query = selectOnly(balanceAdjustments)
      ..addColumns([balanceAdjustments.id.count()])
      ..where(balanceAdjustments.walletId.equals(walletId));
    return (await query.getSingle()).read(balanceAdjustments.id.count()) ?? 0;
  }
}
