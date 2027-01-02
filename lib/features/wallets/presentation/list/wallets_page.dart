import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/widgets/header/detail_header.dart';
import 'wallets_viewmodel.dart';
import 'wallet_summary_card.dart';
import 'wallet_card.dart';
import '../form/wallet_form_page.dart';
import '../detail/wallet_detail_page.dart';
import '../model/wallet_view_data.dart';

class WalletsPage extends StatefulWidget {
  const WalletsPage({super.key});

  @override
  State<WalletsPage> createState() => _WalletsPageState();
}

class _WalletsPageState extends State<WalletsPage> {
  late final WalletsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = getIt<WalletsViewModel>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      floatingActionButton: FloatingActionButton(
        onPressed: _onAddWallet,
        tooltip: 'Add wallet',
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        child: Column(
          children: [
            DetailHeader(
              title: 'Wallets',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: LiveData<List<WalletViewData>>(
                label: 'wallets',
                load: () => _viewModel.walletsStream,
                builder: (context, wallets) {
                  if (wallets.isEmpty) return _buildEmptyState();
                  final totalBalance = wallets.fold<int>(
                    0,
                    (sum, wallet) => sum + wallet.balance,
                  );
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                    children: [
                      WalletSummaryCard(
                        walletsCount: wallets.length,
                        totalBalance: totalBalance,
                      ),
                      const SizedBox(height: 16),
                      if (wallets.any((w) => w.isArchived))
                        Text(
                          'Total includes archived wallets.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      for (final archived in [false, true])
                        if (wallets.any((w) => w.isArchived == archived)) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              archived ? 'Archived wallets' : 'Your wallets',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          for (final wallet in wallets)
                            if (wallet.isArchived == archived)
                              WalletCard(
                                wallet: wallet,
                                onTap: () => _onWalletTap(wallet),
                              ),
                        ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onAddWallet() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddWalletPage()),
    );
  }

  Widget _buildEmptyState() => ListFeedback(
    icon: Icons.account_balance_wallet_outlined,
    title: 'No wallets yet',
    message:
        'Create a wallet for cash or a bank account to start tracking transactions.',
    action: 'Add wallet',
    onAction: _onAddWallet,
  );

  void _onWalletTap(WalletViewData wallet) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WalletDetailPage(walletId: wallet.id),
      ),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }
}
