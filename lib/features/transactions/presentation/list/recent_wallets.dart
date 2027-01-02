import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../wallets/presentation/list/wallets_page.dart';
import '../../../wallets/presentation/list/wallets_viewmodel.dart';
import '../../../wallets/presentation/model/wallet_view_data.dart';

class RecentWallets extends StatefulWidget {
  const RecentWallets({super.key});

  @override
  State<RecentWallets> createState() => _RecentWalletsState();
}

class _RecentWalletsState extends State<RecentWallets> {
  final _model = getIt<WalletsViewModel>();
  late final _wallets = _model.recentWallets;

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<WalletViewData>>(
    stream: _wallets,
    builder: (context, snapshot) {
      final wallets = snapshot.data;
      if (wallets == null || wallets.isEmpty) return const SizedBox.shrink();
      return Material(
        color: Theme.of(context).colorScheme.surface,
        child: Semantics(
          button: true,
          label: 'Current balances. View all wallets',
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WalletsPage()),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 12, 10),
              child: Row(
                children: [
                  for (final wallet in wallets)
                    Expanded(child: _Balance(wallet)),
                  const Icon(Icons.chevron_right_rounded, size: 20),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Balance extends StatelessWidget {
  const _Balance(this.wallet);
  final WalletViewData wallet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(wallet.icon, size: 16, color: wallet.color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  wallet.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              CurrencyFormatter.formatVNDWithSymbol(wallet.balance),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
