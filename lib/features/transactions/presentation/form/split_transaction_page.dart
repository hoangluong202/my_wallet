import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/thousand_separator_input_formatter.dart';
import '../../../../core/widgets/dialogs/confirm_dialog.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../../../categories/presentation/list/categories_viewmodel.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../../../categories/presentation/widgets/hierarchical_category_picker.dart';
import '../../domain/transaction_split.dart';
import '../model/transaction_view_data.dart';
import '../viewmodel/transactions_viewmodel.dart';

class _Part {
  _Part(TransactionViewData original)
    : categoryId = original.category.id,
      note = TextEditingController(text: original.note);

  String categoryId;
  final TextEditingController note;
  late bool showNote = note.text.isNotEmpty;
  final amount = TextEditingController();
  int get value => int.tryParse(amount.text.replaceAll('.', '')) ?? 0;
  set value(int n) => amount.text = n > 0 ? CurrencyFormatter.formatVND(n) : '';

  SplitPart get payload => (
    categoryId: categoryId,
    amount: value,
    note: note.text.isEmpty ? null : note.text,
  );

  void dispose() {
    amount.dispose();
    note.dispose();
  }
}

class SplitTransactionPage extends StatefulWidget {
  const SplitTransactionPage({super.key, required this.original});
  final TransactionViewData original;
  @override
  State<SplitTransactionPage> createState() => _SplitTransactionPageState();
}

class _SplitTransactionPageState extends State<SplitTransactionPage> {
  final categories = getIt<CategoriesViewModel>();
  final vm = getIt<TransactionsViewModel>();
  final parts = <_Part>[];
  TransactionViewData get original => widget.original;
  final money = CurrencyFormatter.formatVNDWithSymbol;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    parts.addAll([_Part(original), _Part(original)]);
    divide();
  }

  @override
  void dispose() {
    for (final part in parts) {
      part.dispose();
    }
    categories.dispose();
    super.dispose();
  }

  void divide() {
    final base = original.amount ~/ parts.length;
    final extra = original.amount % parts.length;
    for (final (i, part) in parts.indexed) {
      part.value = base + (i < extra ? 1 : 0);
    }
  }

  // Keep earlier allocations intact. Editing the last row adjusts its neighbour.
  void rebalance(_Part edited) {
    final other = edited == parts.last ? parts[parts.length - 2] : parts.last;
    var remaining = original.amount;
    for (final part in parts) {
      if (part != other) {
        remaining = (remaining - part.value).clamp(0, original.amount);
      }
    }
    other.value = remaining;
  }

  void add() {
    final donor = parts.lastWhere(
      (p) => p.value >= 2,
      orElse: () => parts.last,
    );
    final next = _Part(original)..value = donor.value ~/ 2;
    donor.value -= next.value;
    parts.add(next);
  }

  void remove(_Part part) {
    parts.remove(part);
    if (part.value <= original.amount - parts.last.value) {
      parts.last.value += part.value;
    } else {
      divide();
    }
    part.dispose();
  }

  Future<void> submit() async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Split into ${parts.length} transactions?',
      content:
          'The first part replaces the original. You can edit or delete each part separately. Your wallet balance stays the same.',
      confirmText: 'Split',
      icon: Icons.call_split_rounded,
    );
    if (!mounted || confirmed != true) return;
    setState(() => saving = true);
    try {
      await vm.splitTransaction(original, [for (final p in parts) p.payload]);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError
                ? e.message
                : 'Could not save the split. No changes were made.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Split transaction')),
        body: SafeArea(
          child: LiveData<List<CategoryViewData>>(
            label: 'categories',
            load: () => categories.categoriesStream,
            builder: (context, all) {
              final choices = all
                  .where((c) => c.type == original.category.type)
                  .toList();
              final ids = choices.map((c) => c.id).toSet();
              final allocated = parts.fold<BigInt>(
                BigInt.zero,
                (sum, p) => sum + BigInt.from(p.value),
              );
              final remaining = BigInt.from(original.amount) - allocated;
              final valid =
                  remaining == BigInt.zero &&
                  parts.every((p) => p.value > 0 && ids.contains(p.categoryId));
              return AbsorbPointer(
                absorbing: saving,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          Text(
                            '${original.wallet.name} · ${DateFormat('dd/MM/yyyy').format(original.transactionDate)}',
                          ),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                money(original.amount),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              TextButton.icon(
                                onPressed: () => setState(divide),
                                icon: const Icon(Icons.balance),
                                label: const Text('Split equally'),
                              ),
                            ],
                          ),
                          for (final (i, part) in parts.indexed)
                            partCard(
                              i,
                              part,
                              choices,
                              ids.contains(part.categoryId),
                            ),
                          if (parts.length < original.amount)
                            OutlinedButton.icon(
                              onPressed: valid ? () => setState(add) : null,
                              icon: const Icon(Icons.add),
                              label: const Text('Add part'),
                            ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            remaining.isNegative
                                ? 'Over by ${formatted(-remaining)}'
                                : 'Allocated  ${formatted(allocated)}   ·   Remaining  ${formatted(remaining)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: valid
                                  ? null
                                  : Theme.of(context).colorScheme.error,
                            ),
                          ),
                          if (!valid && remaining == BigInt.zero)
                            const Text(
                              'Each part needs a category and a positive amount.',
                              textAlign: TextAlign.center,
                            ),
                          FilledButton(
                            onPressed: valid && !saving ? submit : null,
                            child: Text(
                              saving
                                  ? 'Saving…'
                                  : 'Split into ${parts.length} transactions',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String formatted(BigInt amount) =>
      '${amount.toString().replaceAllMapped(RegExp(r"\B(?=(\d{3})+(?!\d))"), (_) => ".")} đ';

  Widget partCard(
    int index,
    _Part part,
    List<CategoryViewData> choices,
    bool available,
  ) {
    return Card(
      key: ObjectKey(part),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Part ${index + 1}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: part.showNote ? 'Hide note' : 'Show note',
                  onPressed: () =>
                      setState(() => part.showNote = !part.showNote),
                  icon: Icon(
                    part.note.text.isEmpty
                        ? Icons.note_add_outlined
                        : Icons.notes_rounded,
                  ),
                ),
                if (parts.length > 2)
                  IconButton(
                    tooltip: 'Remove part',
                    onPressed: () => setState(() => remove(part)),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            HierarchicalCategoryPicker(
              categories: choices,
              selectedCategoryId: part.categoryId,
              onSelected: (category) =>
                  setState(() => part.categoryId = category.id),
            ),
            if (!available) const Text('Select another category.'),
            const SizedBox(height: 12),
            TextField(
              key: ValueKey('amount-$index'),
              controller: part.amount,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandSeparatorInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Amount',
                suffixText: 'đ',
                border: const OutlineInputBorder(),
                errorText: part.value <= 0 ? 'Enter a positive amount' : null,
              ),
              onChanged: (_) => setState(() => rebalance(part)),
            ),
            if (part.showNote)
              TextField(
                controller: part.note,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
          ],
        ),
      ),
    );
  }
}
