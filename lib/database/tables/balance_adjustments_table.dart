import 'package:drift/drift.dart';
import 'wallets_table.dart';

@DataClassName('BalanceAdjustmentData')
class BalanceAdjustments extends Table {
  TextColumn get id => text()();
  TextColumn get walletId => text().references(Wallets, #id)();
  IntColumn get deltaAmount => integer()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
