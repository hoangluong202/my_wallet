class DebtRepayment {
  const DebtRepayment({
    required this.id,
    required this.obligationId,
    required this.walletId,
    required this.amount,
    required this.repaymentDate,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String obligationId;
  final String walletId;
  final int amount;
  final DateTime repaymentDate;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
}
