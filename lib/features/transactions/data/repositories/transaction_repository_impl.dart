import 'dart:async';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../domain/transaction.dart';
import '../../../wallets/domain/wallet.dart';
import '../../../categories/domain/category.dart';
import '../../../../database/app_database.dart';
import 'transaction_repository.dart';
import '../../presentation/form/transaction_payload.dart';

class TransactionRepositoryImpl implements TransactionRepository {
  final AppDatabase _database;

  TransactionRepositoryImpl(this._database);

  int _applyBalanceEffect(int balance, CategoryType type, int amount) {
    switch (type) {
      case CategoryType.expense:
      case CategoryType.loan:
        return balance - amount;
      case CategoryType.income:
      case CategoryType.debt:
        return balance + amount;
    }
  }

  int _reverseBalanceEffect(int balance, CategoryType type, int amount) {
    switch (type) {
      case CategoryType.expense:
      case CategoryType.loan:
        return balance + amount;
      case CategoryType.income:
      case CategoryType.debt:
        return balance - amount;
    }
  }

  // Private helper methods to map TransactionJoinedModel to Transaction domain
  Transaction _mapToDomain(TransactionJoinedModel joinedData) {
    final wallet = Wallet(
      id: joinedData.wallet.id,
      name: joinedData.wallet.name,
      balance: joinedData.wallet.balance,
      iconCode: joinedData.wallet.iconCode,
      createdAt: joinedData.wallet.createdAt,
      updatedAt: joinedData.wallet.updatedAt,
    );

    // Convert string type to CategoryType enum
    final categoryType = CategoryType.values.firstWhere(
      (e) => e.name == joinedData.category.type,
      orElse: () => CategoryType.expense,
    );

    final category = Category(
      id: joinedData.category.id,
      name: joinedData.category.name,
      type: categoryType,
      iconCode: joinedData.category.iconCode,
      parentCategoryId: joinedData.category.parentCategoryId,
      createdAt: joinedData.category.createdAt,
      updatedAt: joinedData.category.updatedAt,
    );

    return Transaction(
      id: joinedData.transaction.id,
      amount: joinedData.transaction.amount,
      note: joinedData.transaction.note,
      transactionDate: joinedData.transaction.transactionDate,
      wallet: wallet,
      category: category,
      createdAt: joinedData.transaction.createdAt,
      updatedAt: joinedData.transaction.updatedAt,
    );
  }

  List<Transaction> _mapToDomainList(
    List<TransactionJoinedModel> joinedDataList,
  ) {
    return joinedDataList.map(_mapToDomain).toList();
  }

  TransactionsCompanion _payloadToCompanion(TransactionPayload payload) {
    return TransactionsCompanion(
      id: Value(payload.id),
      categoryId: Value(payload.categoryId),
      walletId: Value(payload.walletId),
      amount: Value(payload.amount),
      note: Value(payload.note),
      transactionDate: Value(payload.transactionDate),
      createdAt: Value(payload.createdAt),
      updatedAt: Value(payload.updatedAt),
    );
  }

  @override
  Future<List<Transaction>> getAllTransactions() async {
    try {
      final joinedDataList = await _database.transactionDao
          .getAllTransactions();
      return _mapToDomainList(joinedDataList);
    } catch (e) {
      throw Exception('Failed to get transactions: $e');
    }
  }

  @override
  Stream<List<Transaction>> watchAllTransactions() {
    try {
      return _database.transactionDao.watchAllTransactions().map(
        _mapToDomainList,
      );
    } catch (e) {
      throw Exception('Failed to watch transactions: $e');
    }
  }

  @override
  Stream<List<Transaction>> watchTransactionsByCategoryTree(
    String categoryName,
    DateTime startDate,
    DateTime endDate,
  ) {
    return watchAllTransactions().asyncMap((transactions) async {
      final categories = await _database.categoryDao.getAllCategories();
      final parent = categories
          .where(
            (item) =>
                item.name == categoryName && item.parentCategoryId == null,
          )
          .firstOrNull;
      if (parent == null) return <Transaction>[];
      final ids = <String>{
        parent.id,
        ...categories
            .where((item) => item.parentCategoryId == parent.id)
            .map((item) => item.id),
      };
      return transactions
          .where(
            (transaction) =>
                ids.contains(transaction.category.id) &&
                !transaction.transactionDate.isBefore(startDate) &&
                transaction.transactionDate.isBefore(endDate),
          )
          .toList();
    });
  }

  @override
  Future<List<Transaction>> getTransactionsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final joinedDataList = await _database.transactionDao
          .getTransactionsByDateRange(startDate, endDate);
      return _mapToDomainList(joinedDataList);
    } catch (e) {
      throw Exception('Failed to get transactions by date range: $e');
    }
  }

  @override
  Stream<List<Transaction>> watchTransactionsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    try {
      return _database.transactionDao
          .watchTransactionsByDateRange(startDate, endDate)
          .map(_mapToDomainList);
    } catch (e) {
      throw Exception('Failed to watch transactions by date range: $e');
    }
  }

  @override
  Future<Transaction?> getTransactionById(String id) async {
    try {
      final joinedData = await _database.transactionDao.getTransactionById(id);
      return joinedData != null ? _mapToDomain(joinedData) : null;
    } catch (e) {
      throw Exception('Failed to get transaction: $e');
    }
  }

  @override
  Stream<Transaction?> watchTransactionById(String id) {
    try {
      return _database.transactionDao
          .watchTransactionById(id)
          .map(
            (joinedData) =>
                joinedData != null ? _mapToDomain(joinedData) : null,
          );
    } catch (e) {
      throw Exception('Failed to watch transaction: $e');
    }
  }

  @override
  Future<String> createTransaction(TransactionPayload transaction) async {
    try {
      return await _database.transaction(() async {
        // 1. Insert transaction
        await _database.transactionDao.insertTransaction(
          _payloadToCompanion(transaction),
        );

        // 2. Get category để biết type
        final category = await _database.categoryDao.getCategoryById(
          transaction.categoryId,
        );

        if (category == null) {
          throw Exception('Category not found');
        }

        // 3. Get wallet hiện tại
        final wallet = await _database.walletDao.getWalletById(
          transaction.walletId,
        );

        if (wallet == null) {
          throw Exception('Wallet not found');
        }
        if (wallet.isArchived) {
          throw StateError(
            'An archived wallet cannot receive new transactions',
          );
        }

        final categoryType = CategoryType.values.firstWhere(
          (e) => e.name == category.type,
          orElse: () => CategoryType.expense,
        );

        final newBalance = _applyBalanceEffect(
          wallet.balance,
          categoryType,
          transaction.amount,
        );

        await _database.walletDao.updateWallet(
          WalletsCompanion(
            id: Value(wallet.id),
            name: Value(wallet.name),
            balance: Value(newBalance),
            iconCode: Value(wallet.iconCode),
            createdAt: Value(wallet.createdAt),
            updatedAt: Value(DateTime.now()),
          ),
        );

        if (categoryType == CategoryType.debt ||
            categoryType == CategoryType.loan) {
          await _database.debtDao.insertObligation(
            DebtObligationsCompanion.insert(
              id: const Uuid().v4(),
              principalTransactionId: transaction.id,
              type: categoryType.name,
              principal: transaction.amount,
              createdAt: transaction.transactionDate,
            ),
          );
        }

        return transaction.id;
      });
    } catch (e) {
      throw Exception('Failed to create transaction: $e');
    }
  }

  @override
  Future<void> updateTransaction(TransactionPayload transaction) async {
    try {
      await _database.transaction(() async {
        final oldTransactionData = await _database.transactionDao
            .getTransactionById(transaction.id);
        if (oldTransactionData == null) {
          throw Exception('Transaction not found');
        }

        final oldTransaction = oldTransactionData.transaction;
        final oldCategory = oldTransactionData.category;

        final newCategory = await _database.categoryDao.getCategoryById(
          transaction.categoryId,
        );

        if (newCategory == null) {
          throw Exception('Category not found');
        }

        final oldWallet = await _database.walletDao.getWalletById(
          oldTransaction.walletId,
        );

        if (oldWallet == null) {
          throw Exception('Wallet not found');
        }
        {
          final oldCategoryType = CategoryType.values.firstWhere(
            (e) => e.name == oldCategory.type,
            orElse: () => CategoryType.expense,
          );

          final revertedBalance = _reverseBalanceEffect(
            oldWallet.balance,
            oldCategoryType,
            oldTransaction.amount,
          );

          await _database.walletDao.updateWallet(
            WalletsCompanion(
              id: Value(oldWallet.id),
              name: Value(oldWallet.name),
              balance: Value(revertedBalance),
              iconCode: Value(oldWallet.iconCode),
              createdAt: Value(oldWallet.createdAt),
              updatedAt: Value(DateTime.now()),
            ),
          );
        }

        final newWallet = await _database.walletDao.getWalletById(
          transaction.walletId,
        );

        if (newWallet == null) {
          throw Exception('Wallet not found');
        }
        if (newWallet.isArchived && newWallet.id != oldWallet.id) {
          throw StateError('An archived wallet cannot receive a transaction');
        }

        final newCategoryType = CategoryType.values.firstWhere(
          (e) => e.name == newCategory.type,
          orElse: () => CategoryType.expense,
        );

        final obligation = await _database.debtDao.getByPrincipalTransaction(
          transaction.id,
        );
        if (obligation != null) {
          final repaid = await _database.debtDao.totalRepaid(obligation.id);
          final remainsDebt =
              newCategoryType == CategoryType.debt ||
              newCategoryType == CategoryType.loan;
          if (repaid > 0 &&
              (!remainsDebt ||
                  repaid > transaction.amount ||
                  newCategoryType.name != obligation.type)) {
            throw StateError(
              'A principal transaction with repayments cannot change type or fall below the repaid amount',
            );
          }
          if (!remainsDebt) {
            await _database.debtDao.deleteObligation(obligation.id);
          } else {
            await _database.debtDao.updateObligation(
              DebtObligationsCompanion(
                id: Value(obligation.id),
                principalTransactionId: Value(transaction.id),
                type: Value(newCategoryType.name),
                principal: Value(transaction.amount),
                createdAt: Value(obligation.createdAt),
              ),
            );
          }
        } else if ((newCategoryType == CategoryType.debt ||
                newCategoryType == CategoryType.loan) &&
            oldCategory.type != CategoryType.debt.name &&
            oldCategory.type != CategoryType.loan.name) {
          await _database.debtDao.insertObligation(
            DebtObligationsCompanion.insert(
              id: const Uuid().v4(),
              principalTransactionId: transaction.id,
              type: newCategoryType.name,
              principal: transaction.amount,
              createdAt: transaction.transactionDate,
            ),
          );
        }

        final newBalance = _applyBalanceEffect(
          newWallet.balance,
          newCategoryType,
          transaction.amount,
        );

        await _database.walletDao.updateWallet(
          WalletsCompanion(
            id: Value(newWallet.id),
            name: Value(newWallet.name),
            balance: Value(newBalance),
            iconCode: Value(newWallet.iconCode),
            createdAt: Value(newWallet.createdAt),
            updatedAt: Value(DateTime.now()),
          ),
        );

        await _database.transactionDao.updateTransaction(
          _payloadToCompanion(transaction),
        );
      });
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  @override
  Future<void> deleteTransaction(String id) async {
    try {
      await _database.transaction(() async {
        final transactionData = await _database.transactionDao
            .getTransactionById(id);

        if (transactionData == null) {
          throw Exception('Transaction not found');
        }

        final transaction = transactionData.transaction;
        final category = transactionData.category;

        final wallet = await _database.walletDao.getWalletById(
          transaction.walletId,
        );

        if (wallet == null) {
          throw Exception('Wallet not found');
        }

        final categoryType = CategoryType.values.firstWhere(
          (e) => e.name == category.type,
          orElse: () => CategoryType.expense,
        );

        final obligation = await _database.debtDao.getByPrincipalTransaction(
          id,
        );
        if (obligation != null &&
            await _database.debtDao.repaymentCount(obligation.id) > 0) {
          throw StateError(
            'Delete repayments before deleting this debt or loan transaction',
          );
        }

        final newBalance = _reverseBalanceEffect(
          wallet.balance,
          categoryType,
          transaction.amount,
        );

        await _database.walletDao.updateWallet(
          WalletsCompanion(
            id: Value(wallet.id),
            name: Value(wallet.name),
            balance: Value(newBalance),
            iconCode: Value(wallet.iconCode),
            createdAt: Value(wallet.createdAt),
            updatedAt: Value(DateTime.now()),
          ),
        );

        // Older connections may not enforce SQLite's ON DELETE CASCADE.
        if (obligation != null) {
          await _database.debtDao.deleteObligation(obligation.id);
        }
        await _database.transactionDao.deleteTransaction(id);
      });
    } catch (e) {
      throw Exception('Failed to delete transaction: $e');
    }
  }

  // NEW: Get transactions by category
  @override
  Future<List<Transaction>> getTransactionsByCategory(String categoryId) async {
    try {
      final joinedDataList = await _database.transactionDao
          .getTransactionsByCategory(categoryId);
      return _mapToDomainList(joinedDataList);
    } catch (e) {
      throw Exception('Failed to get transactions by category: $e');
    }
  }

  @override
  Stream<List<Transaction>> watchTransactionsByCategory(String categoryId) {
    return _database.transactionDao
        .watchTransactionsByCategory(categoryId)
        .map(_mapToDomainList);
  }

  @override
  Future<List<Transaction>> getTransactionsByCategoryIds(
    List<String> categoryIds,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final joinedDataList = await _database.transactionDao
          .getTransactionsByCategoryIds(categoryIds, startDate, endDate);
      return _mapToDomainList(joinedDataList);
    } catch (e) {
      throw Exception('Failed to get transactions by category ids: $e');
    }
  }

  @override
  Future<Map<int, Map<String, int>>> getDailyIncomeExpenseByMonth(
    int year,
    int month,
  ) async {
    try {
      final startDate = DateTime(year, month, 1);
      final endDate = DateTime(year, month + 1, 0, 23, 59, 59);

      final transactions = await getTransactionsByDateRange(startDate, endDate);

      // Initialize result map for all days in month
      final result = <int, Map<String, int>>{};
      final daysInMonth = endDate.day;

      for (int day = 1; day <= daysInMonth; day++) {
        result[day] = {'income': 0, 'expense': 0};
      }

      // Aggregate transactions by day and type
      for (final transaction in transactions) {
        final day = transaction.transactionDate.day;
        final categoryType = transaction.category.type;

        if (categoryType == CategoryType.income) {
          result[day]!['income'] = result[day]!['income']! + transaction.amount;
        } else if (categoryType == CategoryType.expense) {
          result[day]!['expense'] =
              result[day]!['expense']! + transaction.amount;
        }
      }

      return result;
    } catch (e) {
      throw Exception('Failed to get daily income/expense: $e');
    }
  }

  @override
  Stream<Map<int, Map<String, int>>> watchDailyIncomeExpenseByMonth(
    int year,
    int month,
  ) {
    try {
      final startDate = DateTime(year, month, 1);
      final endDate = DateTime(year, month + 1, 0, 23, 59, 59);

      return watchTransactionsByDateRange(startDate, endDate).asyncMap((
        transactions,
      ) async {
        // Initialize result map for all days in month
        final result = <int, Map<String, int>>{};
        final daysInMonth = endDate.day;

        for (int day = 1; day <= daysInMonth; day++) {
          result[day] = {'income': 0, 'expense': 0};
        }

        // Aggregate transactions by day and type
        for (final transaction in transactions) {
          final day = transaction.transactionDate.day;
          final categoryType = transaction.category.type;

          if (categoryType == CategoryType.income) {
            result[day]!['income'] =
                result[day]!['income']! + transaction.amount;
          } else if (categoryType == CategoryType.expense) {
            result[day]!['expense'] =
                result[day]!['expense']! + transaction.amount;
          }
        }

        return result;
      });
    } catch (e) {
      throw Exception('Failed to watch daily income/expense: $e');
    }
  }

  @override
  Future<Map<String, int>> getCategoryExpensesByMonth(
    int year,
    int month,
  ) async {
    try {
      final startDate = DateTime(year, month, 1);
      final endDate = DateTime(year, month + 1, 0, 23, 59, 59);

      final transactions = await getTransactionsByDateRange(startDate, endDate);

      // Roll child expenses into their parent so the overview never counts
      // parent and child as separate slices.
      final result = <String, int>{};
      final categoryData = await _database.categoryDao.getAllCategories();
      final categoryById = {for (final item in categoryData) item.id: item};

      for (final transaction in transactions) {
        final categoryType = transaction.category.type;

        if (categoryType == CategoryType.expense) {
          final parentId = transaction.category.parentCategoryId;
          final categoryName = parentId == null
              ? transaction.category.name
              : categoryById[parentId]?.name ?? transaction.category.name;
          result[categoryName] =
              (result[categoryName] ?? 0) + transaction.amount;
        }
      }

      return result;
    } catch (e) {
      throw Exception('Failed to get category expenses: $e');
    }
  }

  @override
  Stream<Map<String, int>> watchCategoryExpensesByMonth(int year, int month) {
    try {
      final startDate = DateTime(year, month, 1);
      final endDate = DateTime(year, month + 1, 0, 23, 59, 59);

      return watchTransactionsByDateRange(startDate, endDate).asyncMap((
        transactions,
      ) async {
        // Aggregate expenses by category name
        final result = <String, int>{};
        final categoryData = await _database.categoryDao.getAllCategories();
        final categoryById = {for (final item in categoryData) item.id: item};

        for (final transaction in transactions) {
          final categoryType = transaction.category.type;

          if (categoryType == CategoryType.expense) {
            final parentId = transaction.category.parentCategoryId;
            final categoryName = parentId == null
                ? transaction.category.name
                : categoryById[parentId]?.name ?? transaction.category.name;
            result[categoryName] =
                (result[categoryName] ?? 0) + transaction.amount;
          }
        }

        return result;
      });
    } catch (e) {
      throw Exception('Failed to watch category expenses: $e');
    }
  }
}
