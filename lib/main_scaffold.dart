import 'features/transactions/presentation/detail/transaction_details_page.dart';
import 'package:flutter/material.dart';
import 'core/constants/navigation_items.dart';
import 'core/widgets/bottom_navigation/custom_bottom_bar.dart';
import 'core/widgets/custom_fab.dart';
import 'features/auth/presentation/home/home_page.dart';
import 'features/transactions/presentation/list/transactions_page.dart';
import 'features/transactions/presentation/form/add_transaction_page.dart';
import 'features/budget/presentation/list/budget_page.dart';
import 'features/user/presentation/user_page.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _selectedIndex = 0;

  late final List<Widget?> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      HomePage(
        onBudget: () {
          setState(() {
            _pages[2] = BudgetPage(key: UniqueKey());
            _selectedIndex = 2;
          });
        },
      ),
      null,
      null,
      null,
    ];
  }

  void _onTabSelected(int index) {
    setState(() {
      _pages[index] ??= _createPage(index);
      _selectedIndex = index;
    });
  }

  Widget _createPage(int index) {
    switch (index) {
      case 1:
        return const TransactionsPage();
      case 2:
        return const BudgetPage();
      case 3:
        return const UserPage();
      default:
        return const HomePage();
    }
  }

  void _onFabPressed() async {
    String? savedId;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddTransactionPage(onSaved: (id) => savedId = id),
      ),
    );

    if (mounted && result == true) {
      _onTabSelected(1);
      final id = savedId;
      if (id != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Saved'),
              action: SnackBarAction(
                label: 'View',
                onPressed: () {
                  if (mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            TransactionDetailsPage(transactionId: id),
                      ),
                    );
                  }
                },
              ),
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            for (var index = 0; index < _pages.length; index++)
              IgnorePointer(
                ignoring: index != _selectedIndex,
                child: AnimatedOpacity(
                  key: ValueKey(index),
                  opacity: index == _selectedIndex ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  child: _pages[index] ?? const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: CustomFab(onPressed: _onFabPressed),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: CustomBottomBar(
        selectedIndex: _selectedIndex,
        onTabSelected: _onTabSelected,
        items: NavigationItems.mainNavItems,
      ),
    );
  }
}
