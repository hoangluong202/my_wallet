import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/debt_obligation.dart';
import '../../domain/debt_repayment.dart';
import 'debt_loans_viewmodel.dart';

class DebtLoansPage extends StatefulWidget {
  const DebtLoansPage({super.key});

  @override
  State<DebtLoansPage> createState() => _DebtLoansPageState();
}

class _DebtLoansPageState extends State<DebtLoansPage> {
  late final DebtLoansViewModel _viewModel =
      GetIt.instance<DebtLoansViewModel>();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Debts and loans')),
    body: StreamBuilder<List<DebtObligation>>(
      stream: _viewModel.obligations,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('${snapshot.error}'));
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Center(child: Text('No debts or loans recorded'));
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
    final borrowed = obligation.type.name == 'debt';
    final message = switch (obligation.missingLink) {
      MissingDebtLink.transaction => 'Original transaction missing',
      MissingDebtLink.wallet => 'Original wallet missing',
      MissingDebtLink.category => 'Original category missing',
      null => null,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              borrowed ? 'Borrowed' : 'Lent',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            if (message != null) ...[
              Text(
                '$message. This record is read-only.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              Text(DateFormatter.formatDate(obligation.createdAt)),
            ] else
              Text(
                'Remaining: ${CurrencyFormatter.formatVND(obligation.remaining)}',
              ),
            Text(
              'Principal: ${CurrencyFormatter.formatVND(obligation.principal)}',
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
                builder: (context, snapshot) => Column(
                  children: (snapshot.data ?? [])
                      .map(
                        (item) => _RepaymentRow(
                          repayment: item,
                          viewModel: viewModel,
                          readOnly: message != null,
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRepaymentDialog(BuildContext context) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          obligation.type.name == 'debt'
              ? 'Record repayment'
              : 'Record collection',
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Amount (VND)'),
            validator: (value) {
              final amount = int.tryParse((value ?? '').replaceAll('.', ''));
              if (amount == null ||
                  amount <= 0 ||
                  amount > obligation.remaining) {
                return 'Enter an amount up to the remaining balance';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final amount = int.parse(controller.text.replaceAll('.', ''));
              try {
                await viewModel.addRepayment(
                  obligation: obligation,
                  amount: amount,
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(
                    dialogContext,
                  ).showSnackBar(SnackBar(content: Text('$error')));
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
  }
}

class _RepaymentRow extends StatelessWidget {
  const _RepaymentRow({
    required this.repayment,
    required this.viewModel,
    required this.readOnly,
  });
  final bool readOnly;
  final DebtRepayment repayment;
  final DebtLoansViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(CurrencyFormatter.formatVND(repayment.amount)),
    subtitle: Text(
      '${repayment.repaymentDate.year}-${repayment.repaymentDate.month.toString().padLeft(2, '0')}-${repayment.repaymentDate.day.toString().padLeft(2, '0')}',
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
                onPressed: () => viewModel.deleteRepayment(repayment.id),
              ),
            ],
          ),
  );

  Future<void> _edit(BuildContext context) async {
    final controller = TextEditingController(text: '${repayment.amount}');
    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit repayment'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount (VND)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              int.tryParse(controller.text.replaceAll('.', '')),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || amount <= 0) return;
    await viewModel.updateRepayment(
      DebtRepayment(
        id: repayment.id,
        obligationId: repayment.obligationId,
        walletId: repayment.walletId,
        amount: amount,
        repaymentDate: repayment.repaymentDate,
        note: repayment.note,
        createdAt: repayment.createdAt,
        updatedAt: DateTime.now(),
      ),
    );
  }
}
