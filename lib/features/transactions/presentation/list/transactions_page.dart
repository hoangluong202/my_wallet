import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/injector.dart';
import 'transactions_tab_content.dart';
import 'transaction_filter_sheet.dart';
import '../model/transaction_filter.dart';
import '../model/transaction_view_data.dart';
import '../viewmodel/transactions_viewmodel.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  late final TransactionsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = getIt<TransactionsViewModel>();
  }

  DateTime? selectedMonth;
  TransactionFilter filter = const TransactionFilter();

  Future<void> openFilters() async {
    final result = await showModalBottomSheet<TransactionFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => TransactionFilterSheet(initial: filter),
    );
    if (mounted && result != null) setState(() => filter = result);
  }

  void clearFilters() => setState(() => filter = const TransactionFilter());

  Widget results(DateTime start, {bool future = false}) {
    final applied = filter;
    return LiveData<List<TransactionViewData>>(
      key: ValueKey((start, applied, future)),
      label: 'transactions',
      load: () =>
          _viewModel.watchPeriod(start, future: future, filter: applied),
      builder: (context, rows) {
        if (rows.isEmpty && applied.active) {
          return ListFeedback(
            icon: Icons.filter_alt_off_outlined,
            title: 'No matching transactions',
            message: 'Try another date or remove a filter.',
            action: 'Clear filters',
            onAction: clearFilters,
          );
        }
        return TransactionsTabContent(
          key: PageStorageKey((start, applied)),
          transactions: rows,
          isFuture: future,
          showSummary: !future,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    return Scaffold(
      body: LiveData<List<DateTime>>(
        key: ValueKey(current),
        label: 'transactions',
        load: () => _viewModel.watchPastMonths(current),
        builder: (context, history) {
          final pastMonths = history.isEmpty
              ? [DateTime(now.year, now.month - 1)]
              : history;
          final periods = [
            ...pastMonths,
            current,
            DateTime(now.year, now.month + 1),
          ];
          final format = DateFormat('MM/yyyy');
          final tabTitles = [
            ...pastMonths.map(format.format),
            'This Month',
            'Future',
          ];
          final selected = selectedMonth == null
              ? -1
              : periods.indexOf(selectedMonth!);
          return DefaultTabController(
            key: ValueKey(periods.join(',')),
            length: periods.length,
            initialIndex: selected < 0 ? pastMonths.length : selected,
            child: Column(
              children: [
                Row(
                  children: [
                    if (filter.useTabs)
                      Expanded(
                        child: TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          onTap: (i) => selectedMonth = periods[i],
                          tabs: tabTitles
                              .map((title) => Tab(text: title))
                              .toList(),
                        ),
                      ),
                    if (!filter.useTabs)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Text(filter.period),
                        ),
                      ),
                    TextButton(
                      onPressed: openFilters,
                      child: const Text('Filters'),
                    ),
                  ],
                ),
                if (filter.active)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            filter.criteria.isEmpty
                                ? 'Filtered by date'
                                : filter.criteria,
                          ),
                        ),
                        IconButton(
                          onPressed: clearFilters,
                          tooltip: 'Clear filters',
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: filter.useTabs
                      ? Builder(
                          builder: (context) =>
                              NotificationListener<ScrollEndNotification>(
                                onNotification: (event) {
                                  if (event.depth == 0 &&
                                      event.metrics.axis == Axis.horizontal) {
                                    selectedMonth =
                                        periods[DefaultTabController.of(
                                          context,
                                        ).index];
                                  }
                                  return false;
                                },
                                child: TabBarView(
                                  children: List.generate(
                                    periods.length,
                                    (index) => results(
                                      periods[index],
                                      future: index == periods.length - 1,
                                    ),
                                  ),
                                ),
                              ),
                        )
                      : results(current),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
