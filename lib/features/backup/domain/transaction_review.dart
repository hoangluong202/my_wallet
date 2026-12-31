import '../../../database/app_database.dart';
import 'backup_data.dart';

class TransactionIssue {
  final TransactionData row;
  final bool missingWallet;
  final bool missingCategory;
  bool get invalidAmount => row.amount <= 0;

  TransactionIssue(this.row, this.missingWallet, this.missingCategory);

  String get description => [
    if (invalidAmount) 'invalid amount',
    if (missingWallet) 'missing wallet',
    if (missingCategory) 'missing category',
  ].join(', ');
}

typedef TransactionCorrection = ({
  String? walletId,
  String? categoryId,
  int? amount,
});

extension TransactionReview on BackupData {
  List<TransactionIssue> get transactionIssues {
    final walletIds = wallets.map((w) => w.id).toSet();
    final categoryIds = categories.map((c) => c.id).toSet();
    final issues = <TransactionIssue>[];
    for (final row in transactions) {
      final walletMissing = !walletIds.contains(row.walletId);
      final categoryMissing = !categoryIds.contains(row.categoryId);
      if (row.amount <= 0 || walletMissing || categoryMissing) {
        issues.add(TransactionIssue(row, walletMissing, categoryMissing));
      }
    }
    return issues;
  }

  // Never replay a ledger operation or mutate the source snapshot.
  BackupData correctedCopy(Map<String, TransactionCorrection> corrections) {
    final issues = {for (final issue in transactionIssues) issue.row.id: issue};
    final copy = BackupData(
      createdAt: createdAt,
      databaseVersion: databaseVersion,
      appVersion: appVersion,
      wallets: wallets,
      categories: categories,
      balanceAdjustments: balanceAdjustments,
      debtObligations: debtObligations,
      debtRepayments: debtRepayments,
      budgets: budgets,
      budgetRevisions: budgetRevisions,
      excludedRevisions: excludedRevisions,
      transactions: transactions.map((row) {
        final issue = issues[row.id];
        final fix = corrections[row.id];
        if (issue == null || fix == null) return row;
        return row.copyWith(
          walletId: issue.missingWallet ? fix.walletId : null,
          categoryId: issue.missingCategory ? fix.categoryId : null,
          amount: issue.invalidAmount ? fix.amount : null,
        );
      }).toList(),
    );
    copy.validate();
    return copy;
  }
}
