import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../../database/app_database.dart';
import '../../../categories/domain/category.dart';
import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';
import 'debt_repository.dart';

class DebtRepositoryImpl implements DebtRepository {
  DebtRepositoryImpl(this._database);
  final AppDatabase _database;

  Future<DebtObligation> _toDomain(DebtObligationData item) async {
    final transaction = await _database.transactionDao.getTransactionById(
      item.principalTransactionId,
    );
    if (transaction == null) {
      throw StateError('Principal transaction not found');
    }
    final repayments = await _database.debtDao.getRepayments(item.id);
    return DebtObligation(
      id: item.id,
      principalTransactionId: item.principalTransactionId,
      type: CategoryType.values.byName(item.type),
      principal: item.principal,
      repaid: repayments.fold(0, (sum, repayment) => sum + repayment.amount),
      walletId: transaction.transaction.walletId,
      createdAt: item.createdAt,
    );
  }

  DebtRepayment _mapRepayment(DebtRepaymentData item) => DebtRepayment(
    id: item.id,
    obligationId: item.obligationId,
    walletId: item.walletId,
    amount: item.amount,
    repaymentDate: item.repaymentDate,
    note: item.note,
    createdAt: item.createdAt,
    updatedAt: item.updatedAt,
  );

  @override
  Stream<List<DebtObligation>> watchObligations() =>
      _database.debtDao.watchAllObligations().asyncMap((items) async {
        final result = <DebtObligation>[];
        for (final item in items) {
          result.add(await _toDomain(item));
        }
        return result;
      });

  @override
  Stream<List<DebtRepayment>> watchRepayments(String obligationId) => _database
      .debtDao
      .watchRepayments(obligationId)
      .map((items) => items.map(_mapRepayment).toList());

  Future<int> _remaining(String obligationId, {String? excludingId}) async {
    final obligation = await _database.debtDao.getObligation(obligationId);
    if (obligation == null) throw StateError('Debt or loan not found');
    final repayments = await _database.debtDao.getRepayments(obligationId);
    final repaid = repayments
        .where((item) => item.id != excludingId)
        .fold(0, (sum, item) => sum + item.amount);
    return obligation.principal - repaid;
  }

  int _walletEffect(String type, int amount) =>
      type == 'debt' ? -amount : amount;

  @override
  Future<String> addRepayment({
    required String obligationId,
    required String walletId,
    required int amount,
    required DateTime date,
    String? note,
  }) async {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount');
    final id = const Uuid().v4();
    await _database.transaction(() async {
      final remaining = await _remaining(obligationId);
      if (amount > remaining) {
        throw StateError('Repayment exceeds remaining amount');
      }
      final obligation = (await _database.debtDao.getObligation(obligationId))!;
      final wallet = await _database.walletDao.getWalletById(walletId);
      if (wallet == null || wallet.isArchived) {
        throw StateError('Active wallet not found');
      }
      await _database.debtDao.insertRepayment(
        DebtRepaymentsCompanion.insert(
          id: id,
          obligationId: obligationId,
          walletId: walletId,
          amount: amount,
          note: Value(note),
          repaymentDate: date,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await _database.walletDao.updateBalance(
        walletId,
        wallet.balance + _walletEffect(obligation.type, amount),
      );
    });
    return id;
  }

  @override
  Future<void> updateRepayment(DebtRepayment repayment) async {
    await _database.transaction(() async {
      final old = await _database.debtDao.getRepayment(repayment.id);
      if (old == null) throw StateError('Repayment not found');
      final obligation = await _database.debtDao.getObligation(
        old.obligationId,
      );
      if (obligation == null || repayment.obligationId != old.obligationId) {
        throw StateError('Repayment obligation cannot be changed');
      }
      if (repayment.amount <= 0 ||
          repayment.amount >
              await _remaining(old.obligationId, excludingId: old.id)) {
        throw StateError('Repayment exceeds remaining amount');
      }
      final oldWallet = await _database.walletDao.getWalletById(old.walletId);
      final newWallet = await _database.walletDao.getWalletById(
        repayment.walletId,
      );
      if (oldWallet == null || newWallet == null || newWallet.isArchived) {
        throw StateError('Active wallet not found');
      }
      final effect = _walletEffect(obligation.type, 1);
      await _database.walletDao.updateBalance(
        old.walletId,
        oldWallet.balance - effect * old.amount,
      );
      final refreshedNewWallet = await _database.walletDao.getWalletById(
        repayment.walletId,
      );
      await _database.walletDao.updateBalance(
        repayment.walletId,
        refreshedNewWallet!.balance + effect * repayment.amount,
      );
      await _database.debtDao.updateRepayment(
        DebtRepaymentsCompanion(
          id: Value(repayment.id),
          obligationId: Value(repayment.obligationId),
          walletId: Value(repayment.walletId),
          amount: Value(repayment.amount),
          note: Value(repayment.note),
          repaymentDate: Value(repayment.repaymentDate),
          createdAt: Value(old.createdAt),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  @override
  Future<void> deleteRepayment(String repaymentId) async {
    await _database.transaction(() async {
      final repayment = await _database.debtDao.getRepayment(repaymentId);
      if (repayment == null) throw StateError('Repayment not found');
      final obligation = await _database.debtDao.getObligation(
        repayment.obligationId,
      );
      final wallet = await _database.walletDao.getWalletById(
        repayment.walletId,
      );
      if (obligation == null || wallet == null) {
        throw StateError('Related record not found');
      }
      await _database.walletDao.updateBalance(
        wallet.id,
        wallet.balance - _walletEffect(obligation.type, repayment.amount),
      );
      await _database.debtDao.deleteRepayment(repaymentId);
    });
  }
}
