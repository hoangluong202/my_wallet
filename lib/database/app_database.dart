import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'tables/wallets_table.dart';
import 'tables/users_table.dart';
import 'tables/categories_table.dart';
import 'tables/transactions_table.dart';
import 'tables/budgets_table.dart';
import 'tables/balance_adjustments_table.dart';
import 'tables/debt_obligations_table.dart';
import 'tables/debt_repayments_table.dart';
import 'tables/budget_revisions_table.dart';
import 'daos/wallet_dao.dart';
import 'daos/user_dao.dart';
import 'daos/category_dao.dart';
import 'daos/transaction_dao.dart';
import 'daos/budget_dao.dart';
import 'daos/balance_adjustment_dao.dart';
import 'daos/debt_dao.dart';
import 'daos/budget_revision_dao.dart';

export 'daos/user_dao.dart';
export 'daos/wallet_dao.dart';
export 'daos/category_dao.dart';
export 'daos/transaction_dao.dart';
export 'daos/budget_dao.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Wallets,
    Users,
    Categories,
    Transactions,
    Budgets,
    BalanceAdjustments,
    DebtObligations,
    DebtRepayments,
    BudgetRevisions,
  ],
  daos: [
    WalletDao,
    UserDao,
    CategoryDao,
    TransactionDao,
    BudgetDao,
    BalanceAdjustmentDao,
    DebtDao,
    BudgetRevisionDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 14;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 8) {
          // Add parentCategoryId column to categories table
          await m.addColumn(categories, categories.parentCategoryId);
        }
        if (from < 9) {
          // Remove UNIQUE constraint on parentCategoryId to allow multiple children per parent
          // Note: SQLite doesn't support dropping constraints directly,
          // but the new schema without UNIQUE will be enforced on INSERT/UPDATE
        }
        if (from < 10) {
          await m.createTable(budgets);
        }
        if (from < 11) {
          await m.addColumn(wallets, wallets.isArchived);
        }
        if (from < 12) {
          await m.createTable(balanceAdjustments);
        }
        if (from < 13) {
          await m.createTable(debtObligations);
          await m.createTable(debtRepayments);
        }
        if (from < 14) {
          await m.createTable(budgetRevisions);
          await customStatement('''
            INSERT INTO budget_revisions (id, budget_id, category_id, effective_month, amount)
            SELECT 'legacy-' || id, id, category_id, start_date, estimated_amount
            FROM budgets
          ''');
        }
      },
    );
  }

  // Delete database file
  Future<void> deleteDatabase() async {
    final file = File(await _getDatabasePath());
    if (await file.exists()) {
      await file.delete();
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'my_wallet.db'));
    return NativeDatabase.createInBackground(file);
  });
}

Future<String> _getDatabasePath() async {
  final dbFolder = await getApplicationDocumentsDirectory();
  return p.join(dbFolder.path, 'my_wallet.db');
}
