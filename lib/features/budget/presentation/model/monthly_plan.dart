import 'package:uuid/uuid.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../form/budget_payload.dart';
import 'budget_view_data.dart';

class PlanLine {
  PlanLine(this.category, {this.source, this.blocked})
    : selected = blocked == null,
      amount = source == null
          ? ''
          : CurrencyFormatter.formatVND(source.estimatedAmount);

  final CategoryViewData category;
  final BudgetViewData? source;
  final String? blocked;
  bool selected;
  String amount;
  int get limit => int.tryParse(amount.replaceAll('.', '')) ?? 0;
}

class MonthlyPlan {
  MonthlyPlan(
    this.target,
    this.categories,
    Set<String> existing,
    List<BudgetViewData> source,
  ) {
    final reserved = {...existing};
    for (final budget in source) {
      final category = categories[budget.categoryId];
      if (category == null) {
        unavailable++;
        continue;
      }
      final reason = existing.contains(category.id)
          ? 'Already budgeted'
          : conflicts(category, reserved)
          ? 'Overlapping category'
          : null;
      lines.add(PlanLine(category, source: budget, blocked: reason));
      if (reason == null) reserved.add(category.id);
    }
    available = categories.values
        .where((c) => !conflicts(c, reserved))
        .toList();
  }

  final DateTime target;
  final Map<String, CategoryViewData> categories;
  final lines = <PlanLine>[];
  late final List<CategoryViewData> available;
  int unavailable = 0;
  bool dirty = false;

  bool conflicts(CategoryViewData c, Set<String> ids) =>
      ids.contains(c.id) ||
      ids.contains(c.parentCategoryId) ||
      ids.any((id) => categories[id]?.parentCategoryId == c.id);

  void add(CategoryViewData category) {
    lines.insert(0, PlanLine(category));
    available.removeWhere((c) => conflicts(c, {category.id}));
    dirty = true;
  }

  Iterable<PlanLine> get eligible => lines.where((l) => l.blocked == null);
  Iterable<PlanLine> get selected => eligible.where((l) => l.selected);
  int get total => selected.fold(0, (sum, l) => sum + l.limit);

  List<BudgetPayload> payloads() {
    final now = DateTime.now();
    return [
      for (final line in selected)
        BudgetPayload(
          id: const Uuid().v4(),
          categoryId: line.category.id,
          estimatedAmount: line.limit,
          startDate: DateTime(target.year, target.month),
          endDate: DateTime(target.year, target.month + 1, 0),
          createdAt: now,
          updatedAt: now,
        ),
    ];
  }
}
