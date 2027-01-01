import 'package:flutter/material.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/list/categories_viewmodel.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../../../wallets/presentation/list/wallets_viewmodel.dart';
import '../../../wallets/presentation/model/wallet_view_data.dart';
import '../constants/transaction_type.dart';
import '../model/transaction_filter.dart';

class TransactionFilterSheet extends StatefulWidget {
  const TransactionFilterSheet({super.key, required this.initial});
  final TransactionFilter initial;
  @override
  State<TransactionFilterSheet> createState() => _TransactionFilterSheetState();
}

class _TransactionFilterSheetState extends State<TransactionFilterSheet> {
  late final types = {...widget.initial.types};
  late CategoryViewData? category = widget.initial.category;
  late WalletViewData? wallet = widget.initial.wallet;
  late DateTimeRange? range = widget.initial.range;
  late bool allTime = widget.initial.allTime;
  final categories = getIt<CategoriesViewModel>();
  final wallets = getIt<WalletsViewModel>();

  @override
  void dispose() {
    categories.dispose();
    wallets.dispose();
    super.dispose();
  }

  TransactionFilter get draft => TransactionFilter(
    types: Set.unmodifiable(types),
    category: category,
    wallet: wallet,
    range: range,
    allTime: allTime,
  );

  void setPeriod(DateTimeRange? dates, {bool all = false}) {
    setState(() {
      range = dates;
      allTime = all;
    });
  }

  Future<void> pick(bool single) async {
    final first = DateTime(1900);
    final last = DateTime(2200, 12, 31);
    if (single) {
      final date = await showDatePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDate: range?.start ?? DateTime.now(),
      );
      if (mounted && date != null) {
        setPeriod(DateTimeRange(start: date, end: date));
      }
    } else {
      final dates = await showDateRangePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDateRange: range,
      );
      if (mounted && dates != null) setPeriod(dates);
    }
  }

  Widget picker<T extends Object>(
    String label,
    List<T> items,
    T? value,
    String Function(T) id,
    String Function(T) name,
    ValueChanged<T?> change,
  ) {
    final selected = value == null
        ? null
        : items.where((item) => id(item) == id(value)).firstOrNull;
    return DropdownButtonFormField<T>(
      key: ValueKey((label, selected)),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      hint: Text('All ${label.toLowerCase()}'),
      items: [
        DropdownMenuItem<T>(
          value: null,
          child: Text('All ${label.toLowerCase()}'),
        ),
        for (final item in items)
          DropdownMenuItem<T>(
            value: item,
            child: Text(name(item), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (item) => setState(() => change(item)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleSmall;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filters',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    types.clear();
                    wallet = null;
                    category = null;
                    range = null;
                    allTime = false;
                  }),
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Date', style: heading),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Month tabs'),
                  selected: draft.useTabs,
                  onSelected: (_) => setPeriod(null),
                ),
                ChoiceChip(
                  label: const Text('All time'),
                  selected: allTime,
                  onSelected: (_) => setPeriod(null, all: true),
                ),
                ChoiceChip(
                  label: const Text('Day'),
                  selected: range != null && range!.start == range!.end,
                  onSelected: (_) => pick(true),
                ),
                ChoiceChip(
                  label: const Text('Date range'),
                  selected: range != null && range!.start != range!.end,
                  onSelected: (_) => pick(false),
                ),
              ],
            ),
            if (range != null) Text(draft.period),
            const SizedBox(height: 16),
            Text('Type', style: heading),
            Wrap(
              spacing: 8,
              children: [
                for (final type in CategoryType.values)
                  FilterChip(
                    label: Text(TransactionTypeConstants.getStyle(type).label),
                    selected: types.contains(type),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        types.add(type);
                      } else {
                        types.remove(type);
                      }
                      if (types.isNotEmpty && !types.contains(category?.type)) {
                        category = null;
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            LiveData<List<CategoryViewData>>(
              label: 'categories',
              load: () => categories.categoriesStream,
              builder: (context, items) {
                final names = {for (final c in items) c.id: c.name};
                return picker<CategoryViewData>(
                  'Categories',
                  items
                      .where((c) => types.isEmpty || types.contains(c.type))
                      .toList(),
                  category,
                  (c) => c.id,
                  (c) => c.parentCategoryId == null
                      ? c.name
                      : '${names[c.parentCategoryId] ?? "Other"} › ${c.name}',
                  (c) => category = c,
                );
              },
            ),
            const SizedBox(height: 16),
            LiveData<List<WalletViewData>>(
              label: 'wallets',
              load: () => wallets.walletsStream,
              builder: (context, items) => picker<WalletViewData>(
                'Wallets',
                items,
                wallet,
                (w) => w.id,
                (w) => w.isArchived ? '${w.name} (archived)' : w.name,
                (w) => wallet = w,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(context, draft),
              child: const Text('Apply filters'),
            ),
          ],
        ),
      ),
    );
  }
}
