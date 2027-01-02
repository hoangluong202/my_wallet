import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../core/di/injector.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../../../core/widgets/list_feedback.dart';
import '../../../../../core/widgets/month_picker_bottom_sheet.dart';
import '../../../../categories/presentation/list/categories_viewmodel.dart';
import '../../../../categories/presentation/model/category_view_data.dart';
import '../../../../transactions/presentation/model/monthly_spending.dart';
import '../../../../transactions/presentation/model/transaction_view_data.dart';
import 'monthly_bars.dart';

class CategoryChartSettings {
  DateTime end = DateTime.now();
  int length = 6;
  List<String> ids = [];
}

class CategoryMonthlyChart extends StatefulWidget {
  const CategoryMonthlyChart({
    super.key,
    required this.transactions,
    required this.settings,
  });
  final List<TransactionViewData> transactions;
  final CategoryChartSettings settings;
  @override
  State<CategoryMonthlyChart> createState() => _CategoryMonthlyChartState();
}

class _CategoryMonthlyChartState extends State<CategoryMonthlyChart> {
  final vm = getIt<CategoriesViewModel>();
  CategoryChartSettings get settings => widget.settings;
  static const colors = [
    Color(0xff2563bb),
    Color(0xffb45309),
    Color(0xff087f69),
  ];
  final date = DateFormat('MMM yyyy');

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> choose(MonthlySpending data, List<String> ids) async {
    final draft = [...ids];
    final choices = data.expenses.keys.toList()
      ..sort((a, b) => data.label(a).compareTo(data.label(b)));
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: FractionallySizedBox(
            heightFactor: .75,
            child: Column(
              children: [
                ListTile(
                  title: Text('Compare categories (${draft.length}/3)'),
                  subtitle: const Text('Parent totals include subcategories.'),
                  trailing: TextButton(
                    onPressed: () => update(draft.clear),
                    child: const Text('Clear'),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: choices.length,
                    itemBuilder: (ctx, i) {
                      final id = choices[i];
                      final selected = draft.contains(id);
                      final conflict = data.overlaps(id, draft);
                      return CheckboxListTile(
                        value: selected,
                        title: Text(data.label(id)),
                        subtitle: conflict
                            ? const Text('Overlaps a selected category')
                            : null,
                        onChanged: !selected && (conflict || draft.length >= 3)
                            ? null
                            : (value) => update(() {
                                if (selected) {
                                  draft.remove(id);
                                } else {
                                  draft.add(id);
                                }
                              }),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: draft.isEmpty
                          ? null
                          : () => Navigator.pop(ctx, draft),
                      child: const Text('Apply'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => settings.ids = result);
  }

  Future<void> pickEnd() async {
    final month = await showMonthPickerBottomSheet(
      context: context,
      initialMonth: settings.end,
    );
    if (mounted && month != null) setState(() => settings.end = month);
  }

  Widget totals(MonthlySpending data, List<String> ids, {int? index}) {
    final amounts = [
      for (final id in ids)
        index == null ? data.total(id) : data.value(id, index),
    ];
    final money = CurrencyFormatter.formatVNDWithSymbol;
    return Column(
      children: [
        for (final (i, id) in ids.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(Icons.circle, color: colors[i], size: 12),
                const SizedBox(width: 8),
                Expanded(child: Text(data.label(id))),
                Text(
                  money(amounts[i]),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        if (ids.length > 1) ...[
          const Divider(),
          Row(
            children: [
              const Expanded(child: Text('Total')),
              Text(
                money(amounts.reduce((a, b) => a + b)),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LiveData<List<CategoryViewData>>(
    label: 'categories',
    load: () => vm.categoriesStream,
    builder: (context, categories) {
      final data = MonthlySpending(
        widget.transactions,
        categories,
        settings.end,
        settings.length,
      );
      final ids = data.selection(settings.ids);
      final period =
          '${date.format(data.months.first)} – ${date.format(data.months.last)}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final length in [6, 12])
                ChoiceChip(
                  label: Text('${length}M'),
                  selected: settings.length == length,
                  onSelected: (_) => setState(() => settings.length = length),
                ),
              TextButton.icon(
                onPressed: pickEnd,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text('To ${date.format(settings.end)}'),
              ),
            ],
          ),
          if (data.expenses.isEmpty)
            const Text('Create an expense category to track spending.')
          else ...[
            OutlinedButton.icon(
              onPressed: () => choose(data, ids),
              icon: const Icon(Icons.tune),
              label: const Text('Choose categories'),
            ),
            if (ids.isEmpty || ids.every((id) => data.total(id) == 0))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No spending in this period.',
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              MonthlyBars(
                key: ValueKey((settings.length, settings.end, ids.join(','))),
                months: data.months,
                labels: ids.map(data.label).toList(),
                colors: colors,
                values: [
                  for (int i = 0; i < data.months.length; i++)
                    [for (final id in ids) data.value(id, i)],
                ],
                onMonthTap: (i) => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            date.format(data.months[i]),
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          totals(data, ids, index: i),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                'Swipe for earlier months · Tap a bar for details',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (ids.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(period, style: Theme.of(context).textTheme.titleSmall),
              totals(data, ids),
            ],
          ],
        ],
      );
    },
  );
}
