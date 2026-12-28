import 'package:drift/drift.dart';
import 'transactions_table.dart';

@DataClassName('DebtObligationData')
class DebtObligations extends Table {
  TextColumn get id => text()();
  TextColumn get principalTransactionId => text().unique().references(
    Transactions,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get type => text()(); // debt (borrowed) or loan (lent)
  IntColumn get principal => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
