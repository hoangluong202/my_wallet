import '../../categories/domain/category.dart';

enum MissingDebtLink {
  transaction,
  wallet,
  category,
  paymentWallet,
  inconsistentPrincipal,
}

class DebtObligation {
  const DebtObligation({
    required this.id,
    required this.principalTransactionId,
    required this.type,
    required this.principal,
    required this.repaid,
    required this.walletId,
    this.missingLink,
    this.walletName,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String principalTransactionId;
  final CategoryType? type;
  final int principal;
  final int repaid;
  final String? walletId;
  final String? walletName;
  final String? note;
  final MissingDebtLink? missingLink;
  final DateTime createdAt;

  int get remaining => principal - repaid;
}
