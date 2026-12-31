import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import '../../../database/app_database.dart';

class BackupData {
  final DateTime createdAt;
  final int databaseVersion;
  final String appVersion;
  final List<WalletData> wallets;
  final List<CategoryData> categories;
  final List<TransactionData> transactions;
  final List<BalanceAdjustmentData> balanceAdjustments;
  final List<DebtObligationData> debtObligations;
  final List<DebtRepaymentData> debtRepayments;
  final List<BudgetData> budgets;
  final List<BudgetRevisionData> budgetRevisions;
  final int excludedRevisions;
  BackupData({
    this.excludedRevisions = 0,
    required this.createdAt,
    required this.databaseVersion,
    this.appVersion = '1.0.0+1',
    required this.wallets,
    required this.categories,
    required this.transactions,
    required this.balanceAdjustments,
    required this.debtObligations,
    required this.debtRepayments,
    required this.budgets,
    required this.budgetRevisions,
  });

  Map<String, int> get counts => {
    'Wallets': wallets.length,
    'Categories': categories.length,
    'Transactions': transactions.length,
    'Adjustments': balanceAdjustments.length,
    'Debts and loans': debtObligations.length,
    'Repayments': debtRepayments.length,
    'Budgets': budgets.length,
    'Budget revisions': budgetRevisions.length,
  };

  Map<String, dynamic> get records => {
    'wallets': wallets.map((row) => row.toJson()).toList(),
    'categories': categories.map((row) => row.toJson()).toList(),
    'transactions': transactions.map((row) => row.toJson()).toList(),
    'balanceAdjustments': balanceAdjustments
        .map((row) => row.toJson())
        .toList(),
    'debtObligations': debtObligations.map((row) => row.toJson()).toList(),
    'debtRepayments': debtRepayments.map((row) => row.toJson()).toList(),
    'budgets': budgets.map((row) => row.toJson()).toList(),
    'budgetRevisions': budgetRevisions.map((row) => row.toJson()).toList(),
  };

  static String checksum(Object value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();

  String get contentDigest {
    final data = records;
    for (final rows in data.values) {
      rows.sort(
        (dynamic a, dynamic b) =>
            (a['id'] as String).compareTo(b['id'] as String),
      );
    }
    return checksum(data);
  }

  Uint8List encode() {
    validate();
    final body = <String, dynamic>{
      'format': 'my_wallet_backup',
      'backupVersion': 1,
      'databaseVersion': databaseVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'currency': 'VND',
      'appVersion': appVersion,
      'data': records,
    };
    body['sha256'] = checksum(body);
    return utf8.encode(jsonEncode(body));
  }

  static void check(bool ok) {
    if (!ok) throw const FormatException('Invalid or damaged backup.');
  }

  static BackupData decode(Uint8List bytes, int schema) {
    try {
      final body = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final digest = body.remove('sha256');
      check(
        digest == checksum(body) &&
            body['format'] == 'my_wallet_backup' &&
            body['currency'] == 'VND',
      );
      if (body['backupVersion'] != 1 || body['databaseVersion'] != schema) {
        throw const FormatException('Unsupported backup version.');
      }
      final data = body['data'] as Map<String, dynamic>;
      List<T> read<T>(String key, T Function(Map<String, dynamic>) parse) =>
          List.unmodifiable(
            (data[key] as List).map(
              (row) => parse(row as Map<String, dynamic>),
            ),
          );
      final result = BackupData(
        createdAt: DateTime.parse(body['createdAt']),
        databaseVersion: schema,
        appVersion: body['appVersion'],
        wallets: read('wallets', WalletData.fromJson),
        categories: read('categories', CategoryData.fromJson),
        transactions: read('transactions', TransactionData.fromJson),
        balanceAdjustments: read(
          'balanceAdjustments',
          BalanceAdjustmentData.fromJson,
        ),
        debtObligations: read('debtObligations', DebtObligationData.fromJson),
        debtRepayments: read('debtRepayments', DebtRepaymentData.fromJson),
        budgets: read('budgets', BudgetData.fromJson),
        budgetRevisions: read('budgetRevisions', BudgetRevisionData.fromJson),
      );
      check(mapEqualsDeep(data, result.records));
      result.validate();
      return result;
    } on FormatException catch (e) {
      if (e.message == 'Unsupported backup version.') rethrow;
      throw const FormatException('Invalid or damaged backup.');
    } catch (_) {
      throw const FormatException('Invalid or damaged backup.');
    }
  }

  static bool mapEqualsDeep(
    Map<String, dynamic> input,
    Map<String, dynamic> expected,
  ) {
    if (input.length != expected.length) return false;
    for (final key in expected.keys) {
      final rows = input[key] as List;
      for (var i = 0; i < rows.length; i++) {
        if (!mapEquals(
          rows[i] as Map<String, dynamic>,
          expected[key][i] as Map<String, dynamic>,
        )) {
          return false;
        }
      }
    }
    return true;
  }

  void validate() => _validate(reviewPending: false);

  // Only export can defer fields that the transaction dialog can repair.
  void validateBeforeReview() => _validate(reviewPending: true);

  void _validate({required bool reviewPending}) {
    void require(bool valid, String reason) {
      if (!valid) throw FormatException('Cannot create backup. $reason');
    }

    for (final entry in records.entries) {
      final ids = <String>{};
      for (final row in entry.value) {
        final id = row['id'] as String;
        require(
          id.trim().isNotEmpty && ids.add(id),
          'Missing or duplicate ID in ${entry.key}.',
        );
      }
    }
    final walletIds = wallets.map((w) => w.id).toSet();
    final cats = {for (final c in categories) c.id: c};
    final tx = {for (final t in transactions) t.id: t};
    final remaining = {for (final d in debtObligations) d.id: d.principal};
    final principals = <String>{};
    for (final w in wallets) {
      require(w.name.runes.length >= 2, 'Check wallet names.');
    }
    for (final c in categories) {
      require(
        c.name.runes.length >= 2 &&
            const {'expense', 'income', 'loan', 'debt'}.contains(c.type),
        'Check category names and types.',
      );
      if (c.parentCategoryId != null) {
        final parent = cats[c.parentCategoryId];
        require(
          parent != null &&
              parent.type == c.type &&
              parent.parentCategoryId == null,
          'A category has an invalid parent.',
        );
      }
    }
    for (final t in transactions) {
      if (reviewPending) {
        require(walletIds.isNotEmpty, 'Add a wallet before exporting.');
        require(cats.isNotEmpty, 'Add a category before exporting.');
        continue;
      }
      require(t.amount > 0, 'A transaction has an invalid amount.');
      require(
        walletIds.contains(t.walletId),
        'A transaction is missing its wallet.',
      );
      require(
        cats.containsKey(t.categoryId),
        'A transaction is missing its category.',
      );
    }
    for (final a in balanceAdjustments) {
      require(
        walletIds.contains(a.walletId) && a.deltaAmount != 0,
        'Check wallet adjustments.',
      );
    }
    for (final d in debtObligations) {
      final t = tx[d.principalTransactionId];
      require(
        t != null &&
            principals.add(t.id) &&
            d.principal > 0 &&
            (t.amount == d.principal || (reviewPending && t.amount <= 0)) &&
            (d.type == 'debt' || d.type == 'loan') &&
            (cats[t.categoryId]?.type == d.type ||
                (reviewPending &&
                    !cats.containsKey(t.categoryId) &&
                    categories.any((c) => c.type == d.type))),
        'A debt or loan has a missing or inconsistent principal transaction.',
      );
    }
    for (final r in debtRepayments) {
      final left = remaining[r.obligationId];
      require(
        walletIds.contains(r.walletId) &&
            left != null &&
            r.amount > 0 &&
            left >= r.amount,
        'Check repayment amounts and linked wallets or debts.',
      );
      remaining[r.obligationId] = left! - r.amount;
    }
    final problems = budgetProblems;
    if (problems.isNotEmpty) {
      throw FormatException('Cannot create backup. ${problems.values.first}');
    }
  }

  Map<String, String> get budgetProblems {
    final expense = categories
        .where((c) => c.type == 'expense')
        .map((c) => c.id)
        .toSet();
    final ids = budgets.map((b) => b.id).toSet();
    final problems = <String, String>{};
    final periods = <(String, int)>{};
    final revised = <String>{};
    for (final b in budgets) {
      if (!expense.contains(b.categoryId)) {
        problems[b.id] = 'Missing or non-expense category';
      } else if (b.estimatedAmount <= 0 || !b.endDate.isAfter(b.startDate)) {
        problems[b.id] = 'Invalid budget dates or amount';
      }
    }
    for (final r in budgetRevisions) {
      if (!ids.contains(r.budgetId) ||
          !expense.contains(r.categoryId) ||
          r.amount <= 0 ||
          !periods.add((
            r.budgetId,
            r.effectiveMonth.millisecondsSinceEpoch ~/ 1000,
          ))) {
        problems.putIfAbsent(r.budgetId, () => 'Invalid revision history');
      }
      revised.add(r.budgetId);
    }
    for (final id in ids.difference(revised)) {
      problems.putIfAbsent(id, () => 'Missing revision history');
    }
    return problems;
  }

  BackupData excludingBudgets(Set<String> ids) {
    final kept = budgetRevisions
        .where((r) => !ids.contains(r.budgetId))
        .toList();
    return BackupData(
      createdAt: createdAt,
      databaseVersion: databaseVersion,
      appVersion: appVersion,
      wallets: wallets,
      categories: categories,
      transactions: transactions,
      balanceAdjustments: balanceAdjustments,
      debtObligations: debtObligations,
      debtRepayments: debtRepayments,
      budgets: budgets.where((b) => !ids.contains(b.id)).toList(),
      budgetRevisions: kept,
      excludedRevisions:
          excludedRevisions + budgetRevisions.length - kept.length,
    );
  }
}
