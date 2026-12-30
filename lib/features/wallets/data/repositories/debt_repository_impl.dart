import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../../database/app_database.dart';
import '../../../../database/daos/debt_dao.dart';
import '../../../categories/domain/category.dart';
import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';
import 'debt_repository.dart';

class DebtRepositoryImpl implements DebtRepository {
  DebtRepositoryImpl(this._database);
  final AppDatabase _database;

  DebtObligation _toDomain(DebtSummary summary) {
    final item = summary.obligation;
    MissingDebtLink? missingLink;
    if (!summary.hasTransaction) {
      missingLink = MissingDebtLink.transaction;
    } else if (summary.walletId == null) {
      missingLink = MissingDebtLink.wallet;
    } else if (!summary.hasCategory) {
      missingLink = MissingDebtLink.category;
    }
    return DebtObligation(
      id: item.id,
      principalTransactionId: item.principalTransactionId,
      type: CategoryType.values.byName(item.type),
      principal: item.principal,
      repaid: summary.repaid,
      walletId: summary.walletId,
      missingLink: missingLink,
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
  Future<void> deleteEmptyOrphans() async {
    await _database.debtDao.deleteEmptyOrphans();
  }

  @override
  Future<void> deleteOrphan(String obligationId) async {
    await _database.transaction(() async {
      final row = await _database.debtDao
          .summaries(obligationId: obligationId)
          .getSingleOrNull();
      if (row == null || row.hasTransaction) {
        throw StateError(
          'Only records without an original transaction can be removed.',
        );
      }
      // Forget the history only after confirmation. No new money moves.
      await _database.debtDao.deleteRepaymentsForObligation(obligationId);
      await _database.debtDao.deleteObligation(obligationId);
    });
  }

  @override
  Stream<List<DebtObligation>> watchObligations() => _database.debtDao
      .summaries()
      .watch()
      .map((rows) => rows.map(_toDomain).toList());

  @override
  Stream<List<DebtRepayment>> watchRepayments(String obligationId) => _database
      .debtDao
      .watchRepayments(obligationId)
      .map((items) => items.map(_mapRepayment).toList());

  Future<DebtObligation> _requireLinkedObligation(String id) async {
    final summary = await _database.debtDao
        .summaries(obligationId: id)
        .getSingleOrNull();
    if (summary == null) throw StateError('Debt or loan not found');
    final obligation = _toDomain(summary);
    if (obligation.missingLink != null) {
      throw StateError('This incomplete debt or loan is read-only');
    }
    return obligation;
  }

  int _walletEffect(CategoryType type, int amount) =>
      type == CategoryType.debt ? -amount : amount;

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
      final obligation = await _requireLinkedObligation(obligationId);
      if (amount > obligation.remaining) {
        throw StateError('Repayment exceeds remaining amount');
      }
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
      final obligation = await _requireLinkedObligation(old.obligationId);
      if (repayment.obligationId != old.obligationId) {
        throw StateError('Repayment obligation cannot be changed');
      }
      if (repayment.amount <= 0 ||
          repayment.amount > obligation.remaining + old.amount) {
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
      final obligation = await _requireLinkedObligation(repayment.obligationId);
      final wallet = await _database.walletDao.getWalletById(
        repayment.walletId,
      );
      if (wallet == null) {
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
