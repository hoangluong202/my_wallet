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
  BackupData({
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

  void validate() {
    for (final rows in records.values) {
      final ids = <String>{};
      for (final row in rows) {
        final id = row['id'] as String;
        check(id.trim().isNotEmpty && ids.add(id));
      }
    }
    final walletIds = wallets.map((w) => w.id).toSet();
    final cats = {for (final c in categories) c.id: c};
    final tx = {for (final t in transactions) t.id: t};
    final remaining = {for (final d in debtObligations) d.id: d.principal};
    final principals = <String>{};
    for (final w in wallets) {
      check(w.name.runes.length >= 2);
    }
    for (final c in categories) {
      check(
        c.name.runes.length >= 2 &&
            const {'expense', 'income', 'loan', 'debt'}.contains(c.type),
      );
      if (c.parentCategoryId != null) {
        final parent = cats[c.parentCategoryId];
        check(
          parent != null &&
              parent.type == c.type &&
              parent.parentCategoryId == null,
        );
      }
    }
    for (final t in transactions) {
      check(
        t.amount > 0 &&
            walletIds.contains(t.walletId) &&
            cats.containsKey(t.categoryId),
      );
    }
    for (final a in balanceAdjustments) {
      check(walletIds.contains(a.walletId) && a.deltaAmount != 0);
    }
    for (final d in debtObligations) {
      final t = tx[d.principalTransactionId];
      check(
        t != null &&
            principals.add(t.id) &&
            t.amount == d.principal &&
            (d.type == 'debt' || d.type == 'loan') &&
            cats[t.categoryId]?.type == d.type,
      );
    }
    for (final r in debtRepayments) {
      final left = remaining[r.obligationId];
      check(
        walletIds.contains(r.walletId) &&
            left != null &&
            r.amount > 0 &&
            left >= r.amount,
      );
      remaining[r.obligationId] = left! - r.amount;
    }
    final budgetIds = budgets.map((b) => b.id).toSet();
    final periods = <(String, int)>{};
    final revised = <String>{};
    for (final b in budgets) {
      check(
        cats[b.categoryId]?.type == 'expense' &&
            b.estimatedAmount > 0 &&
            b.endDate.isAfter(b.startDate),
      );
    }
    for (final r in budgetRevisions) {
      check(
        budgetIds.contains(r.budgetId) &&
            cats[r.categoryId]?.type == 'expense' &&
            r.amount > 0 &&
            periods.add((
              r.budgetId,
              r.effectiveMonth.millisecondsSinceEpoch ~/ 1000,
            )),
      );
      revised.add(r.budgetId);
    }
    check(revised.containsAll(budgetIds));
  }
}
