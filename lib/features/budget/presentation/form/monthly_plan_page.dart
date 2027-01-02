import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/thousand_separator_input_formatter.dart';
import '../../../../core/widgets/month_picker_bottom_sheet.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../model/monthly_plan.dart';
import '../viewmodel/budget_viewmodel.dart';

class MonthlyPlanPage extends StatefulWidget {
  const MonthlyPlanPage({super.key, required this.target});
  final DateTime target;
  @override
  State<MonthlyPlanPage> createState() => _MonthlyPlanPageState();
}

class _MonthlyPlanPageState extends State<MonthlyPlanPage> {
  final vm = getIt<BudgetViewModel>();
  final scroll = ScrollController();
  late DateTime source;
  MonthlyPlan? plan;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    source = DateTime(widget.target.year, widget.target.month - 1);
    load(source);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> load(DateTime month) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final draft = await vm.loadPlan(widget.target, month);
      if (!mounted) return;
      setState(() {
        plan = draft;
        source = month;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              error = 'Could not load budgets and spending. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changeSource() async {
    final month = await showMonthPickerBottomSheet(
      context: context,
      initialMonth: source,
    );
    if (!mounted || month == null || month == source) return;
    if (DateUtils.isSameMonth(month, widget.target)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a different month to copy from.')),
      );
      return;
    }
    if (plan?.dirty == true) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace this draft?'),
          content: const Text(
            'Changing the source month will discard your edits.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    await load(month);
  }

  Future<void> add(MonthlyPlan draft) async {
    final category = await showModalBottomSheet<CategoryViewData>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final c in draft.available)
              ListTile(
                leading: Icon(c.icon, color: c.color),
                title: Text(c.name),
                subtitle: draft.categories[c.parentCategoryId] == null
                    ? null
                    : Text(draft.categories[c.parentCategoryId]!.name),
                onTap: () => Navigator.pop(ctx, c),
              ),
          ],
        ),
      ),
    );
    if (category == null || !mounted) return;
    setState(() => draft.add(category));
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> save(MonthlyPlan draft) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final ok = await vm.addBudgets(draft.payloads());
    if (!mounted) return;
    setState(() {
      busy = false;
      if (!ok) error = vm.errorMessage ?? 'Could not save budgets.';
    });
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final draft = plan;
    final count = draft?.selected.length ?? 0;
    final valid = count > 0 && draft!.selected.every((l) => l.limit > 0);
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !busy || draft == null,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Plan ${DateFormat.yMMMM().format(widget.target)}'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: Text('From ${DateFormat.yMMMM().format(source)}'),
                trailing: TextButton(
                  onPressed: busy ? null : changeSource,
                  child: const Text('Change'),
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Text(error!, style: TextStyle(color: colors.error)),
              if (draft == null && !busy)
                TextButton(
                  onPressed: () => load(source),
                  child: const Text('Retry'),
                ),
              if (draft != null) ...[
                Expanded(
                  child: AbsorbPointer(
                    absorbing: busy,
                    child: ListView(
                      controller: scroll,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        if (draft.lines.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'No budgets to copy. Change the source month or add a category.',
                            ),
                          ),
                        if (draft.unavailable > 0)
                          Text(
                            '${draft.unavailable} unavailable categories skipped',
                          ),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            if (draft.eligible.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  final select = count != draft.eligible.length;
                                  setState(() {
                                    for (final line in draft.eligible) {
                                      line.selected = select;
                                    }
                                    draft.dirty = true;
                                  });
                                },
                                child: Text(
                                  count == draft.eligible.length
                                      ? 'Deselect all'
                                      : 'Select all',
                                ),
                              ),

                            if (draft.available.isNotEmpty)
                              TextButton.icon(
                                onPressed: () => add(draft),
                                icon: const Icon(Icons.add),
                                label: const Text('Add category'),
                              ),
                          ],
                        ),
                        for (final line in draft.eligible)
                          lineCard(draft, line),
                        if (draft.lines.any((l) => l.blocked != null))
                          ExpansionTile(
                            title: const Text('Skipped categories'),
                            children: [
                              for (final line in draft.lines)
                                if (line.blocked != null) lineCard(draft, line),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Selected total  ${CurrencyFormatter.formatVNDWithSymbol(draft.total)}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: busy || !valid ? null : () => save(draft),
                        child: Text(
                          'Create $count ${count == 1 ? "budget" : "budgets"}',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget lineCard(MonthlyPlan draft, PlanLine line) {
    final c = line.category;
    final previous = line.source;
    final money = CurrencyFormatter.formatVNDWithSymbol;
    return Card(
      key: ObjectKey(line),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
        child: Row(
          children: [
            Checkbox(
              value: line.selected,
              semanticLabel: c.name,
              onChanged: line.blocked != null
                  ? null
                  : (value) => setState(() {
                      line.selected = value!;
                      draft.dirty = true;
                    }),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: Theme.of(context).textTheme.titleSmall),
                  if (previous != null)
                    Text(
                      'Spent ${money(previous.spentAmount)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (line.blocked != null)
                    Text(
                      line.blocked!,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                ],
              ),
            ),
            if (line.blocked == null) ...[
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  initialValue: line.amount,
                  enabled: line.selected,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.end,
                  inputFormatters: [ThousandSeparatorInputFormatter()],
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Limit',
                    suffixText: 'đ',
                    border: const OutlineInputBorder(),
                    errorText: line.selected && line.limit <= 0
                        ? 'Enter a limit'
                        : null,
                  ),
                  onChanged: (text) => setState(() {
                    line.amount = text;
                    draft.dirty = true;
                  }),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
