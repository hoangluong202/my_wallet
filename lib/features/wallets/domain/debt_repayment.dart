class DebtRepayment {
  const DebtRepayment({
    required this.id,
    required this.obligationId,
    required this.walletId,
    this.walletName,
    required this.amount,
    required this.repaymentDate,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String obligationId;
  final String walletId;
  final String? walletName;
  final int amount;
  final DateTime repaymentDate;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
}
