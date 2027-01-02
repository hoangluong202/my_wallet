import '../../categories/domain/category.dart';

typedef SplitPart = ({String categoryId, int amount, String? note});

class TransactionSplit {
  TransactionSplit({
    required this.id,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.walletId,
    required this.date,
    required this.updatedAt,
    required this.note,
    required List<SplitPart> parts,
  }) : parts = List.unmodifiable(parts);

  final String id;
  final int amount;
  final CategoryType type;
  final String categoryId;
  final String walletId;
  final DateTime date;
  final DateTime updatedAt;
  final String? note;
  final List<SplitPart> parts;

  void validate() {
    if (type != CategoryType.income && type != CategoryType.expense) {
      throw StateError('Only income and expense transactions can be split.');
    }
    if (parts.length < 2) throw StateError('At least two parts are required.');
    var remaining = amount;
    for (final part in parts) {
      if (part.amount <= 0 || part.amount > remaining) {
        throw StateError('Check the amount of each part.');
      }
      remaining -= part.amount;
    }
    if (remaining != 0) {
      throw StateError('The amounts must match the original total.');
    }
  }
}
