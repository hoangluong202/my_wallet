import '../../../categories/domain/category.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import 'transaction_view_data.dart';

class MonthlySpending {
  MonthlySpending(
    List<TransactionViewData> transactions,
    List<CategoryViewData> categories,
    DateTime end,
    int length,
  ) : months = [
        for (int i = length - 1; i >= 0; i--) DateTime(end.year, end.month - i),
      ],
      expenses = {
        for (final c in categories)
          if (c.type == CategoryType.expense) c.id: c,
      } {
    for (final tx in transactions) {
      if (tx.category.type != CategoryType.expense) continue;
      final date = tx.transactionDate;
      final index =
          (date.year - months.first.year) * 12 +
          date.month -
          months.first.month;
      if (index < 0 || index >= length) continue;
      final category = expenses[tx.category.id];
      if (category == null) continue;
      for (final id in {category.id, category.parentCategoryId}) {
        if (id == null || !expenses.containsKey(id)) continue;
        final series = _values.putIfAbsent(id, () => List.filled(length, 0));
        series[index] += tx.amount;
      }
    }
  }

  final List<DateTime> months;
  final Map<String, CategoryViewData> expenses;
  final _values = <String, List<int>>{};
  int value(String id, int index) => _values[id]?[index] ?? 0;
  int total(String id) => _values[id]?.fold<int>(0, (sum, n) => sum + n) ?? 0;
  String label(String id) {
    final category = expenses[id]!;
    final parent = expenses[category.parentCategoryId];
    return parent == null ? category.name : '${parent.name} › ${category.name}';
  }

  bool overlaps(String id, Iterable<String> selected) => selected.any(
    (other) =>
        expenses[other]?.parentCategoryId == id ||
        expenses[id]?.parentCategoryId == other,
  );

  List<String> selection(List<String> requested) {
    final valid = <String>[];
    for (final id in requested) {
      if (expenses.containsKey(id) && !overlaps(id, valid)) valid.add(id);
    }
    if (valid.isNotEmpty) return valid;
    final roots =
        expenses.keys
            .where(
              (id) => !expenses.containsKey(expenses[id]!.parentCategoryId),
            )
            .toList()
          ..sort((a, b) => total(b).compareTo(total(a)));
    return roots.where((id) => total(id) > 0).take(2).toList();
  }
}
