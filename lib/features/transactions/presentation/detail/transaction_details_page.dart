import 'package:flutter/material.dart';
import '../../../../core/widgets/header/detail_header.dart';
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
                DetailHeader(
                  title: 'Transaction Details',
                  onBack: () => Navigator.pop(context, false),
                  onEdit: () => _onEdit(context, transaction),
                  onDelete: () => _onDelete(context, transaction),
                ),
                Expanded(child: TransactionDetailsCard(transaction)),
                if (transaction.amount >= 2 &&
                    !transaction.wallet.isArchived &&
                    (transaction.category.type == CategoryType.expense ||
                        transaction.category.type == CategoryType.income))
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.call_split_rounded),
                      label: const Text('Split transaction'),
                      onPressed: () async {
                        final saved = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                SplitTransactionPage(original: transaction),
                          ),
                        );
                        if (saved == true && context.mounted) {
                          Navigator.pop(context, true);
                        }
                      },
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
