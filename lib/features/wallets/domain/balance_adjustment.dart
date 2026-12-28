class BalanceAdjustment {
  const BalanceAdjustment({
    required this.id,
    required this.walletId,
    required this.deltaAmount,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String walletId;
  final int deltaAmount;
  final String? note;
  final DateTime createdAt;
}
