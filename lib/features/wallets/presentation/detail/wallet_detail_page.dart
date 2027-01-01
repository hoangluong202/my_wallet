import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:my_wallet/features/wallets/presentation/form/transfer_money_page.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/header/detail_header.dart';
import 'wallet_info_card.dart';
import '../../../../core/utils/currency_formatter.dart';
import 'balance_adjustment_history.dart';
import '../model/wallet_view_data.dart';
import '../list/wallets_viewmodel.dart';
import '../../data/repositories/wallet_repository.dart';
import '../form/wallet_form_page.dart';
import '../../../../core/widgets/notification_widget.dart';

class WalletDetailPage extends StatefulWidget {
  final String walletId;

  const WalletDetailPage({super.key, required this.walletId});

  @override
  State<WalletDetailPage> createState() => _WalletDetailPageState();
}

class _WalletDetailPageState extends State<WalletDetailPage> {
  late final WalletsViewModel _viewModel;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _viewModel = WalletsViewModel(GetIt.instance<WalletRepository>());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<WalletViewData?>(
          stream: _viewModel.watchWallet(widget.walletId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Error loading wallet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Go Back'),
                    ),
                  ],
                ),
              );
            }

            final wallet = snapshot.data;
            if (wallet == null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 64,
                      color: Colors.grey.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Wallet not found',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This wallet may have been deleted',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Go Back'),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: [
                DetailHeader(
                  title: 'Wallet Details',
                  onBack: () => Navigator.pop(context),
                  onEdit: () => _navigateToEdit(context, wallet),
                ),
                Expanded(child: _buildContent(context, wallet)),
                if (!wallet.isArchived) _buildTransferButton(context, wallet),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTransferButton(BuildContext context, WalletViewData wallet) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton.icon(
            onPressed: () => _navigateToTransfer(context, wallet),
            style: FilledButton.styleFrom(
              backgroundColor: wallet.color,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.swap_horiz_rounded, size: 22),
            label: const Text('Transfer money'),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WalletViewData wallet) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WalletInfoCard(wallet: wallet),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(
                wallet.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
              title: Text(
                wallet.isArchived ? 'Restore wallet' : 'Archive wallet',
              ),
              onTap: () => _showArchiveConfirmation(context, wallet),
            ),
            if (wallet.isArchived)
              ListTile(
                textColor: Theme.of(context).colorScheme.error,
                iconColor: Theme.of(context).colorScheme.error,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete permanently'),
                onTap: () => _delete(wallet),
              ),
            const SizedBox(height: 12),
            StreamBuilder(
              stream: _viewModel.watchBalanceAdjustments(wallet.id),
              builder: (context, snapshot) => BalanceAdjustmentHistory(
                adjustments: snapshot.data ?? const [],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _navigateToEdit(
    BuildContext context,
    WalletViewData wallet,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditWalletPage(wallet: wallet)),
    );
  }

  Future<void> _navigateToTransfer(
    BuildContext context,
    WalletViewData wallet,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransferMoneyPage(sourceWallet: wallet),
      ),
    );
  }

  Future<void> _delete(WalletViewData wallet) async {
    if (_deleting) return;
    _deleting = true;
    try {
      final reason = await _viewModel.deletionBlockReason(wallet.id);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (reason != null) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Cannot delete wallet'),
            content: Text(reason),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
      final balance = CurrencyFormatter.formatVNDWithSymbol(wallet.balance);
      final confirmed = await context.showConfirmDialog(
        title: 'Delete wallet permanently?',
        content:
            'Delete "${wallet.name}"? Its balance ($balance) will be removed from your total. This cannot be undone.',
        confirmText: 'Delete',
        isDangerous: true,
      );
      if (confirmed != true || !mounted) return;
      await _viewModel.deleteWallet(wallet.id, expectedBalance: wallet.balance);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ErrorNotification.show(
          context: context,
          message:
              'Could not delete this wallet. Review its balance and history, then try again.',
        );
      }
    } finally {
      _deleting = false;
    }
  }

  Future<void> _showArchiveConfirmation(
    BuildContext context,
    WalletViewData wallet,
  ) async {
    final confirmed = await context.showConfirmDialog(
      title: wallet.isArchived ? 'Restore Wallet?' : 'Archive Wallet?',
      content: wallet.isArchived
          ? 'Restore "${wallet.name}" so it can be used for new transactions?'
          : 'Archive "${wallet.name}"? Its history will remain available, and it will no longer be selectable for new transactions.',
      confirmText: wallet.isArchived ? 'Restore' : 'Archive',
      cancelText: 'Cancel',
      isDangerous: !wallet.isArchived,
    );

    if (confirmed == true && context.mounted) {
      await _setArchived(wallet);
    }
  }

  Future<void> _setArchived(WalletViewData wallet) async {
    try {
      if (wallet.isArchived) {
        await _viewModel.unarchiveWallet(wallet.id);
      } else {
        await _viewModel.archiveWallet(wallet.id);
      }

      if (mounted) {
        SuccessNotification.show(
          context: context,
          message: wallet.isArchived ? 'Wallet restored.' : 'Wallet archived.',
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorNotification.show(
          context: context,
          message: 'Failed to update wallet: $e',
          duration: const Duration(seconds: 2),
        );
      }
    }
  }
}
