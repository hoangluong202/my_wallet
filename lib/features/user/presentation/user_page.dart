import '../../backup/presentation/backup_page.dart';
import 'package:flutter/material.dart';
import '../../wallets/presentation/list/wallets_page.dart';
import '../../categories/presentation/list/categories_page.dart';
import '../../wallets/presentation/list/debt_loans_page.dart';

class UserPage extends StatelessWidget {
  const UserPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget link(IconData icon, String title, Widget page) => ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
    );
    Widget group(List<Widget> children) => Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 88),
        children: [
          Semantics(
            header: true,
            child: Text('Manage', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 16),
          group([
            link(
              Icons.account_balance_wallet_outlined,
              'Wallets',
              const WalletsPage(),
            ),
            const Divider(indent: 56),
            link(
              Icons.handshake_outlined,
              'Debts and loans',
              const DebtLoansPage(),
            ),
            const Divider(indent: 56),
            link(Icons.category_outlined, 'Categories', const CategoriesPage()),
          ]),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text('Data', style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          group([
            link(Icons.backup_outlined, 'Backup & Restore', const BackupPage()),
          ]),
        ],
      ),
    );
  }
}
