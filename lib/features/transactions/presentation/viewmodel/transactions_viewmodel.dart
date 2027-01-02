import '../../domain/transaction_split.dart';
import 'package:flutter/foundation.dart' show listEquals;
import '../model/transaction_view_data.dart';
import '../model/transaction_filter.dart';
import '../../data/repositories/transaction_repository.dart';
import '../form/transaction_payload.dart';

class TransactionsViewModel {
  final TransactionRepository _transactionRepository;

  TransactionsViewModel(this._transactionRepository);

  Stream<List<DateTime>> watchPastMonths(DateTime current) =>
      _transactionRepository
          .watchTransactionMonths()
          .map(
            (months) =>
                months.where((month) => month.isBefore(current)).toList(),
          )
          .distinct(listEquals);

  Stream<List<TransactionViewData>> watchPeriod(
    DateTime start, {
    required bool future,
    TransactionFilter filter = const TransactionFilter(),
  }) {
    final last = filter.range?.end;
    final until = last != null
        ? DateTime(last.year, last.month, last.day + 1)
        : future || filter.allTime
        ? null
        : DateTime(start.year, start.month + 1);
    return _transactionRepository
        .watchTransactionsByDateRange(
          filter.allTime ? null : filter.range?.start ?? start,
          until?.subtract(const Duration(seconds: 1)),
          types: filter.types.map((t) => t.name).toSet(),
          categoryId: filter.category?.id,
          walletId: filter.wallet?.id,
        )
        .map((rows) => rows.map(TransactionViewData.fromDomain).toList());
  }

  Stream<List<TransactionViewData>> watchAllTransactions() {
    return _transactionRepository.watchAllTransactions().map(
      (transactions) => transactions
          .map((transaction) => TransactionViewData.fromDomain(transaction))
          .toList(),
    );
  }

  Stream<TransactionViewData?> watchTransactionById(String transactionId) {
    return _transactionRepository
        .watchTransactionById(transactionId)
        .map(
          (transaction) => transaction == null
              ? null
              : TransactionViewData.fromDomain(transaction),
        );
  }

  Future<String> addTransaction(TransactionPayload transaction) async {
    return await _transactionRepository.createTransaction(transaction);
  }

  Future<void> splitTransaction(
    TransactionViewData original,
    List<SplitPart> parts,
  ) => _transactionRepository.splitTransaction(
    TransactionSplit(
      id: original.id,
      amount: original.amount,
      type: original.category.type,
      categoryId: original.category.id,
      walletId: original.wallet.id,
      date: original.transactionDate,
      updatedAt: original.updatedAt,
      note: original.note,
      parts: parts,
    ),
  );

  Future<void> updateTransaction(TransactionPayload transaction) async {
    return await _transactionRepository.updateTransaction(transaction);
  }

  Future<void> deleteTransaction(String transactionId) async {
    return await _transactionRepository.deleteTransaction(transactionId);
  }

  // Chart data methods
  Stream<Map<int, Map<String, int>>> watchDailyIncomeExpenseByMonth(
    int year,
    int month,
  ) {
    return _transactionRepository.watchDailyIncomeExpenseByMonth(year, month);
  }

  Stream<Map<String, int>> watchCategoryExpensesByMonth(int year, int month) {
    return _transactionRepository.watchCategoryExpensesByMonth(year, month);
  }

  Stream<List<TransactionViewData>> watchCategoryTransactionsByMonth(
    String categoryName,
    int year,
    int month,
  ) {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);
    return _transactionRepository
        .watchTransactionsByCategoryTree(categoryName, start, end)
        .map(
          (transactions) =>
              transactions.map(TransactionViewData.fromDomain).toList(),
        );
  }
}
