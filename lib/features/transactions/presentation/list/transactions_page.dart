import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/injector.dart';
import 'transactions_tab_content.dart';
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
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200, width: 1),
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
                  child: TabBarView(
                    children: List.generate(tabTitles.length, (index) {
                      final future = index == periods.length - 1;
                      final start = periods[index];
                      return LiveData<List<TransactionViewData>>(
                        key: ValueKey(start),
                        label: 'transactions',
                        load: () =>
                            _viewModel.watchPeriod(start, future: future),
                        builder: (context, rows) => TransactionsTabContent(
                          key: PageStorageKey(start),
                          transactions: rows,
                          walletsStream: _walletsViewModel.walletsStream,
                          isFuture: future,
                          showSummary: !future,
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
