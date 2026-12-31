import 'dart:typed_data';
import '../../../database/app_database.dart';
import '../domain/backup_data.dart';

class BackupRepository {
  final AppDatabase db;
  BackupRepository(this.db);

  Future<BackupData> snapshot() => db.transaction(() => _read(forExport: true));

  Future<BackupData> _read({bool forExport = false}) async {
    final budgets = await db.select(db.budgets).get();
    final revisions = await db.select(db.budgetRevisions).get();
    final count = revisions.length;
    if (forExport) {
      // Old deletes could leave revisions behind. Only filter the in-memory
      // export, never modify the source, incoming file or verification read.
      final ids = budgets.map((b) => b.id).toSet();
      revisions.removeWhere((r) => !ids.contains(r.budgetId));
    }
    return BackupData(
      excludedRevisions: count - revisions.length,
      createdAt: DateTime.now().toUtc(),
      databaseVersion: db.schemaVersion,
      wallets: await db.select(db.wallets).get(),
      categories: await db.select(db.categories).get(),
      transactions: await db.select(db.transactions).get(),
      balanceAdjustments: await db.select(db.balanceAdjustments).get(),
      debtObligations: await db.select(db.debtObligations).get(),
      debtRepayments: await db.select(db.debtRepayments).get(),
      budgets: budgets,
      budgetRevisions: revisions,
    );
  }

  BackupData preview(Uint8List bytes) =>
      BackupData.decode(bytes, db.schemaVersion);

  Future<void> restore(
    Uint8List bytes,
    Future<void> Function(Uint8List) saveRecovery,
  ) async {
    final incoming = preview(bytes);
    await db.transaction(() async {
      final before = await _read(forExport: true);
      await saveRecovery(before.encode());
      await db.batch((batch) {
        batch.deleteAll(db.budgetRevisions);
        batch.deleteAll(db.budgets);
        batch.deleteAll(db.debtRepayments);
        batch.deleteAll(db.debtObligations);
        batch.deleteAll(db.balanceAdjustments);
        batch.deleteAll(db.transactions);
        batch.deleteAll(db.categories);
        batch.deleteAll(db.wallets);
        batch.insertAll(db.wallets, incoming.wallets);
        batch.insertAll(
          db.categories,
          incoming.categories.where((c) => c.parentCategoryId == null).toList(),
        );
        batch.insertAll(
          db.categories,
          incoming.categories.where((c) => c.parentCategoryId != null).toList(),
        );
        batch.insertAll(db.transactions, incoming.transactions);
        batch.insertAll(db.balanceAdjustments, incoming.balanceAdjustments);
        batch.insertAll(db.debtObligations, incoming.debtObligations);
        batch.insertAll(db.debtRepayments, incoming.debtRepayments);
        batch.insertAll(db.budgets, incoming.budgets);
        batch.insertAll(db.budgetRevisions, incoming.budgetRevisions);
      });
      final violations = await db
          .customSelect('PRAGMA foreign_key_check')
          .get();
      if (violations.isNotEmpty) throw StateError('Broken references');
      final saved = await _read();
      saved.validate();
      if (saved.contentDigest != incoming.contentDigest) {
        throw StateError('Incomplete restore');
      }
    });
  }
}
