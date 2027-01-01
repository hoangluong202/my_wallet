import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/injector.dart';
import 'transactions_tab_content.dart';
import 'transaction_filter_sheet.dart';
import '../model/transaction_filter.dart';
import '../model/transaction_view_data.dart';
import '../viewmodel/transactions_viewmodel.dart';
import '../../../wallets/presentation/list/wallets_viewmodel.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  late final TransactionsViewModel _viewModel;
  late final WalletsViewModel _walletsViewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = getIt<TransactionsViewModel>();
    _walletsViewModel = getIt<WalletsViewModel>();
  }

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
          walletsStream: _walletsViewModel.walletsStream.map(
            (items) => items
                .where(
                  (w) => applied.wallet == null || w.id == applied.wallet!.id,
                )
                .toList(),
          ),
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
          final thisMonthIndex = pastMonths.length;

          return DefaultTabController(
            // Dùng một ObjectKey dựa trên độ dài titles để tránh lỗi rebuild sai index
            key: ObjectKey(tabTitles.length),
            length: tabTitles.length,
            initialIndex: thisMonthIndex,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: openFilters,
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('Filters'),
                      ),
                      if (filter.active) ...[
                        Expanded(
                          child: InkWell(
                            onTap: openFilters,
                            child: Text(
                              filter.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: clearFilters,
                          tooltip: 'Clear filters',
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ],
                  ),
                ),
                if (filter.useTabs)
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.grey.shade200,
                          width: 1,
                        ),
                      ),
                    ),
                    child: TabBar(
                      isScrollable: tabTitles.length > 3,
                      labelColor: Theme.of(context).colorScheme.primary,
                      unselectedLabelColor: Colors.grey.shade500,
                      indicatorColor: Theme.of(context).colorScheme.primary,
                      tabs: tabTitles.map((title) => Tab(text: title)).toList(),
                    ),
                  ),
                Expanded(
                  child: filter.useTabs
                      ? TabBarView(
                          children: List.generate(
                            periods.length,
                            (index) => results(
                              periods[index],
                              future: index == periods.length - 1,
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
