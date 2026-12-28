import 'package:drift/drift.dart';
import 'debt_obligations_table.dart';
import 'wallets_table.dart';

@DataClassName('DebtRepaymentData')
class DebtRepayments extends Table {
  TextColumn get id => text()();
  TextColumn get obligationId =>
      text().references(DebtObligations, #id, onDelete: KeyAction.cascade)();
  TextColumn get walletId => text().references(Wallets, #id)();
  IntColumn get amount => integer()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get repaymentDate => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK(amount > 0)'];
}
