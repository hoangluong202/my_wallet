import 'package:flutter/material.dart';
import '../../../../core/widgets/list_feedback.dart';
import 'package:get_it/get_it.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../categories/domain/category.dart';
import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';
import 'debt_loans_viewmodel.dart';
import 'repayment_dialog.dart';

class DebtLoansPage extends StatefulWidget {
  const DebtLoansPage({super.key});

  @override
  State<DebtLoansPage> createState() => _DebtLoansPageState();
}

class _DebtLoansPageState extends State<DebtLoansPage> {
  late final DebtLoansViewModel _viewModel =
      GetIt.instance<DebtLoansViewModel>();

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Debts and loans')),
    body: LiveData<List<DebtObligation>>(
      label: 'debts and loans',
      load: _viewModel.loadObligations,
      builder: (context, items) {
        if (items.isEmpty) {
          return const ListFeedback(
            icon: Icons.handshake_outlined,
            title: 'No debts or loans recorded',
            message:
                'Add a Debt transaction when you borrow money or a Loan transaction when you lend it. Track repayments here.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          itemBuilder: (context, index) => _ObligationCard(
            key: ValueKey(items[index].id),
            obligation: items[index],
            viewModel: _viewModel,
          ),
        );
      },
    ),
  );
}

class _ObligationCard extends StatelessWidget {
  const _ObligationCard({
    super.key,
    required this.obligation,
    required this.viewModel,
  });
  final DebtObligation obligation;
  final DebtLoansViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final borrowed = obligation.type == CategoryType.debt;
    final kind = borrowed ? 'debt' : 'loan';
    final message = switch (obligation.missingLink) {
      MissingDebtLink.transaction => 'Original transaction missing',
      MissingDebtLink.wallet => 'Original wallet missing',
      MissingDebtLink.category => 'Original category missing',
      MissingDebtLink.paymentWallet => 'Payment wallet missing',
      MissingDebtLink.inconsistentPrincipal => 'Principal details do not match',
      null => null,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(switch (obligation.type) {
                    CategoryType.debt => 'Borrowed',
                    CategoryType.loan => 'Lent',
                    _ => 'Unknown type',
                  }, style: Theme.of(context).textTheme.titleMedium),
                ),
                if (message == null)
                  IconButton(
                    tooltip: 'Delete $kind',
                    icon: const Icon(Icons.delete_outline),
                    color: Theme.of(context).colorScheme.error,
                    onPressed: () => _deleteObligation(context, kind),
                  ),
              ],
            ),
            Text(
              [
                if (obligation.walletName != null) obligation.walletName!,
                DateFormatter.formatDate(obligation.createdAt),
              ].join(' · '),
            ),
            if (obligation.note?.trim().isNotEmpty == true)
              Text(obligation.note!),
            const SizedBox(height: 6),
            if (message != null) ...[
              Text(
                obligation.missingLink == MissingDebtLink.transaction
                    ? '$message. Payment history only.'
                    : '$message. This record is read-only.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ] else ...[
              Text(
                borrowed ? 'To repay' : 'To collect',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Remaining: ${CurrencyFormatter.formatVND(obligation.remaining)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
            Text(
              'Principal: ${CurrencyFormatter.formatVND(obligation.principal)}',
            ),
            if (obligation.repaid > 0)
              Text(
                '${borrowed ? "Repaid" : "Collected"}: ${CurrencyFormatter.formatVND(obligation.repaid)}',
              ),
            if (message == null && obligation.remaining > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _showRepaymentDialog(context),
                  child: Text(
                    borrowed ? 'Record repayment' : 'Record collection',
                  ),
                ),
              ),
            if (obligation.repaid > 0)
              StreamBuilder<List<DebtRepayment>>(
                stream: viewModel.repayments(obligation.id),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Could not load payment history.');
                  }
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  return Column(
                    children: snapshot.data!
                        .map(
                          (item) => _RepaymentRow(
                            repayment: item,
                            viewModel: viewModel,
                            readOnly: message != null,
                            remaining: obligation.remaining,
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            if (obligation.missingLink == MissingDebtLink.transaction)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete record'),
                  onPressed: () => _deleteOrphan(context),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteObligation(BuildContext context, String kind) async {
    final amount = CurrencyFormatter.formatVND(obligation.principal);
    final confirmed = await context.showConfirmDialog(
      title: 'Delete $kind?',
      content:
          'Delete the $amount VND transaction and all its payments? This will reverse their effects on each wallet.',
      confirmText: 'Delete',
      isDangerous: true,
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await viewModel.deleteObligation(obligation.id);
    } catch (_) {
      if (context.mounted) {
        context.showErrorMessage('Could not delete this $kind.');
      }
    }
  }

  Future<void> _deleteOrphan(BuildContext context) async {
    final confirmed = await context.showConfirmDialog(
      title: 'Delete record?',
      content:
          'Permanently delete this record and its payment history? Wallet balances will stay the same.',
      confirmText: 'Delete',
      isDangerous: true,
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await viewModel.deleteOrphan(obligation.id);
    } catch (_) {
      if (context.mounted) {
        context.showErrorMessage('Could not delete this record.');
      }
    }
  }

  Future<void> _showRepaymentDialog(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => RepaymentDialog(
      title: obligation.type == CategoryType.debt
          ? 'Record repayment'
          : 'Record collection',
      maximum: obligation.remaining,
      wallets: viewModel.paymentWallets(),
      initialWalletId: obligation.walletId,
      onSave: (amount, walletId) => viewModel.addRepayment(
        obligation: obligation,
        walletId: walletId,
        amount: amount,
      ),
    ),
  );
}

class _RepaymentRow extends StatelessWidget {
  const _RepaymentRow({
    required this.repayment,
    required this.viewModel,
    required this.readOnly,
    required this.remaining,
  });
  final bool readOnly;
  final int remaining;
  final DebtRepayment repayment;
  final DebtLoansViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(CurrencyFormatter.formatVND(repayment.amount)),
    subtitle: Text(
      [
        repayment.walletName ?? 'Missing wallet',
        DateFormatter.formatDateTime(repayment.repaymentDate),
        if (repayment.note?.trim().isNotEmpty == true) repayment.note!,
      ].join(' · '),
    ),
    trailing: readOnly
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Edit repayment',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _edit(context),
              ),
              IconButton(
                tooltip: 'Delete repayment',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context),
              ),
            ],
          ),
  );

  Future<void> _delete(BuildContext context) async {
    final amount = CurrencyFormatter.formatVND(repayment.amount);
    final confirmed = await context.showConfirmDialog(
      title: 'Delete payment?',
      content:
          'Reverse this $amount VND payment in ${repayment.walletName} and remove it from the history?',
      confirmText: 'Delete',
      isDangerous: true,
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await viewModel.deleteRepayment(repayment.id);
    } catch (_) {
      if (context.mounted) {
        context.showErrorMessage('Could not delete this payment.');
      }
    }
  }

  Future<void> _edit(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => RepaymentDialog(
      title: 'Edit repayment',
      initialAmount: repayment.amount,
      maximum: remaining + repayment.amount,
      wallets: viewModel.paymentWallets(existingWalletId: repayment.walletId),
      initialWalletId: repayment.walletId,
      onSave: (amount, walletId) => viewModel.updateRepayment(
        DebtRepayment(
          id: repayment.id,
          obligationId: repayment.obligationId,
          walletId: walletId,
          amount: amount,
          repaymentDate: repayment.repaymentDate,
          note: repayment.note,
          createdAt: repayment.createdAt,
          updatedAt: DateTime.now(),
        ),
      ),
    ),
  );
}
