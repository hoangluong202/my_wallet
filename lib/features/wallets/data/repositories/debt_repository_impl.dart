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
    final type = CategoryType.values
        .where((type) => type.name == item.type)
        .firstOrNull;
    MissingDebtLink? missingLink;
    if (!summary.hasTransaction) {
      missingLink = MissingDebtLink.transaction;
    } else if (summary.walletId == null) {
      missingLink = MissingDebtLink.wallet;
    } else if (summary.categoryType == null) {
      missingLink = MissingDebtLink.category;
    } else if ((type != CategoryType.debt && type != CategoryType.loan) ||
        summary.categoryType != item.type ||
        summary.transactionAmount != item.principal) {
      missingLink = MissingDebtLink.inconsistentPrincipal;
    } else if (summary.missingPaymentWallet) {
      missingLink = MissingDebtLink.paymentWallet;
    }
    return DebtObligation(
      id: item.id,
      principalTransactionId: item.principalTransactionId,
      type: type,
      principal: item.principal,
      repaid: summary.repaid,
      walletId: summary.walletId,
      missingLink: missingLink,
      walletName: summary.walletName,
      note: summary.note,
      createdAt: summary.transactionDate ?? item.createdAt,
    );
  }

  DebtRepayment _mapRepayment(DebtRepaymentData item, String? walletName) =>
      DebtRepayment(
        id: item.id,
        obligationId: item.obligationId,
        walletId: item.walletId,
        walletName: walletName,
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
  Future<void> deleteObligation(String obligationId) async {
    await _database.transaction(() async {
      final obligation = await _requireLinkedObligation(obligationId);
      final payments = await _database.debtDao.getRepayments(obligationId);

      // The principal and repayments have opposite signs. A principal edit
      // can move it to a different wallet without moving previous payments.
      final deltas = <String, int>{
        obligation.walletId!: _walletEffect(
          obligation.type,
          obligation.principal,
        ),
      };
      for (final payment in payments) {
        deltas[payment.walletId] =
            (deltas[payment.walletId] ?? 0) -
            _walletEffect(obligation.type, payment.amount);
      }
      for (final entry in deltas.entries) {
        await _changeBalance(entry.key, entry.value);
      }

      // Delete children explicitly on older databases without FK enforcement.
      final count = await _database.debtDao.deleteRepaymentsForObligation(
        obligationId,
      );
      final removed = await _database.debtDao.deleteObligation(obligationId);
      final principal = await _database.transactionDao.deleteTransaction(
        obligation.principalTransactionId,
      );
      if (count != payments.length || removed != 1 || principal != 1) {
        throw StateError('Could not delete the entire debt or loan');
      }
    });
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
      .map(
        (items) => items
            .map((row) => _mapRepayment(row.payment, row.walletName))
            .toList(),
      );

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

  int _walletEffect(CategoryType? type, int amount) => switch (type) {
    CategoryType.debt => -amount,
    CategoryType.loan => amount,
    _ => throw StateError('Invalid debt or loan type'),
  };

  Future<void> _changeBalance(
    String walletId,
    int delta, {
    bool requireActive = false,
  }) async {
    final wallet = await _database.walletDao.getWalletById(walletId);
    if (wallet == null || (requireActive && wallet.isArchived)) {
      throw StateError('Active wallet not found');
    }
    if (delta != 0) {
      await _database.walletDao.updateBalance(walletId, wallet.balance + delta);
    }
  }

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
      await _changeBalance(
        walletId,
        _walletEffect(obligation.type, amount),
        requireActive: true,
      );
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
      if (old.walletId == repayment.walletId) {
        await _changeBalance(
          old.walletId,
          _walletEffect(obligation.type, repayment.amount - old.amount),
        );
      } else {
        await _changeBalance(
          old.walletId,
          -_walletEffect(obligation.type, old.amount),
        );
        await _changeBalance(
          repayment.walletId,
          _walletEffect(obligation.type, repayment.amount),
          requireActive: true,
        );
      }
      final updated = await _database.debtDao.updateRepayment(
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
      if (updated != 1) throw StateError('Repayment was not updated');
    });
  }

  @override
  Future<void> deleteRepayment(String repaymentId) async {
    await _database.transaction(() async {
      final repayment = await _database.debtDao.getRepayment(repaymentId);
      if (repayment == null) throw StateError('Repayment not found');
      final obligation = await _requireLinkedObligation(repayment.obligationId);
      await _changeBalance(
        repayment.walletId,
        -_walletEffect(obligation.type, repayment.amount),
      );
      if (await _database.debtDao.deleteRepayment(repaymentId) != 1) {
        throw StateError('Repayment was not deleted');
      }
    });
  }
}
