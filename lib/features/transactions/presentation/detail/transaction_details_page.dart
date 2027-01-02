import 'package:flutter/material.dart';

import '../../../../core/widgets/dialogs/confirm_dialog.dart';
import '../../../../core/widgets/notification_widget.dart';
import '../form/edit_transaction_page.dart';
import '../form/split_transaction_page.dart';
import '../../../categories/domain/category.dart';
import '../../../../core/di/injector.dart';
import '../viewmodel/transactions_viewmodel.dart';
import '../model/transaction_view_data.dart';
import 'transaction_details_card.dart';

class TransactionDetailsPage extends StatefulWidget {
  final String transactionId;
  const TransactionDetailsPage({super.key, required this.transactionId});

  @override
  State<TransactionDetailsPage> createState() => _TransactionDetailsPageState();
}

class _TransactionDetailsPageState extends State<TransactionDetailsPage> {
  late TransactionsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = getIt<TransactionsViewModel>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<TransactionViewData?>(
          stream: _viewModel.watchTransactionById(widget.transactionId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError || snapshot.data == null) {
              return _buildErrorState(snapshot.error);
            }

            final transaction = snapshot.data!;
            return Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.pop(context, false),
                    ),
                    Expanded(
                      child: Text(
                        'Transaction Details',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'More actions',
                      onSelected: (_) => _onDelete(context, transaction),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
                Expanded(child: TransactionDetailsCard(transaction)),
                SafeArea(
                  top: false,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      TextButton.icon(
                        onPressed: () => _onEdit(context, transaction),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      if (transaction.amount >= 2 &&
                          !transaction.wallet.isArchived &&
                          (transaction.category.type == CategoryType.expense ||
                              transaction.category.type == CategoryType.income))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.call_split_rounded),
                            label: const Text('Split transaction'),
                            onPressed: () async {
                              final saved = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SplitTransactionPage(
                                    original: transaction,
                                  ),
                                ),
                              );
                              if (saved == true && context.mounted) {
                                Navigator.pop(context, true);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildErrorState(Object? error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red),
          SizedBox(height: 16),
          Text('Error loading transaction'),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Go Back'),
          ),
        ],
      ),
    );
  }

  void _onEdit(BuildContext context, TransactionViewData transaction) async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditTransactionPage(transaction: transaction),
      ),
    );
  }

  Future<void> _onDelete(
    BuildContext context,
    TransactionViewData transaction,
  ) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Transaction?',
      content: 'Are you sure you want to delete this transaction?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDangerous: true,
    );

    if (confirmed == true && context.mounted) {
      try {
        await _viewModel.deleteTransaction(transaction.id);
        if (context.mounted) {
          SuccessNotification.show(
            context: context,
            message: 'Transaction deleted successfully',
          );
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (context.mounted) {
          ErrorNotification.show(
            context: context,
            message: 'Failed to delete: $e',
          );
        }
      }
    }
  }
}
