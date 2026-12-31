import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/currency_formatter.dart';
import '../domain/backup_data.dart';
import '../domain/transaction_review.dart';

Future<Map<String, TransactionCorrection>?> reviewTransactions(
  BuildContext context,
  BackupData data,
  List<TransactionIssue> issues,
) async {
  final fixes = <String, TransactionCorrection>{};
  final walletNames = {for (final w in data.wallets) w.id: w.name};
  final categoryNames = {for (final c in data.categories) c.id: c.name};
  final obligations = {
    for (final d in data.debtObligations) d.principalTransactionId: d,
  };
  for (final (index, issue) in issues.indexed) {
    if (!context.mounted) return null;
    final t = issue.row;
    final debt = obligations[t.id];
    final form = GlobalKey<FormState>();
    String? walletId, categoryId;
    int? amount;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text('Review transaction ${index + 1} of ${issues.length}'),
        content: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Check: ${issue.description}.',
                style: Theme.of(dialog).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Text(DateFormat('dd/MM/yyyy HH:mm').format(t.transactionDate)),
              Text(CurrencyFormatter.formatVNDWithSymbol(t.amount)),
              if (t.note?.isNotEmpty ?? false) Text(t.note!),
              if (!issue.missingWallet)
                Text('Wallet: ${walletNames[t.walletId]}'),
              if (!issue.missingCategory)
                Text('Category: ${categoryNames[t.categoryId]}'),
              const SizedBox(height: 12),
              const Text(
                'Changes apply only to this export. Wallet balances stay unchanged. Reports may change after restore. Cancel if unsure.',
              ),
              if (issue.invalidAmount)
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Amount (VND)'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (text) {
                    final value = int.tryParse(text ?? '');
                    if (value == null || value <= 0) {
                      return 'Enter a positive amount';
                    }
                    if (debt != null && value != debt.principal) {
                      return 'Must match the principal';
                    }
                    return null;
                  },
                  onSaved: (text) => amount = int.parse(text!),
                ),
              if (issue.missingWallet)
                _choice('Wallet', {
                  for (final w in data.wallets)
                    w.id: w.isArchived ? '${w.name} (archived)' : w.name,
                }, (v) => walletId = v),
              if (issue.missingCategory)
                _choice('Category', {
                  for (final c in data.categories)
                    if (debt == null || c.type == debt.type)
                      c.id:
                          '${c.type} · ${c.parentCategoryId == null ? '' : '${categoryNames[c.parentCategoryId]} / '}${c.name}',
                }, (v) => categoryId = v),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              Navigator.pop(dialog, true);
            },
            child: Text(index + 1 == issues.length ? 'Use in export' : 'Next'),
          ),
        ],
      ),
    );
    if (accepted != true) return null;
    fixes[t.id] = (walletId: walletId, categoryId: categoryId, amount: amount);
  }
  return fixes;
}

Widget _choice(
  String label,
  Map<String, String> options,
  FormFieldSetter<String> save,
) {
  return DropdownButtonFormField<String>(
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final entry in options.entries)
        DropdownMenuItem(
          value: entry.key,
          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    validator: (value) => value == null
        ? (options.isEmpty
              ? 'Cancel and create a matching ${label.toLowerCase()} first'
              : 'Choose a ${label.toLowerCase()}')
        : null,
    onChanged: (_) {},
    onSaved: save,
  );
}
