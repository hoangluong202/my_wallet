import 'package:flutter/material.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/thousand_separator_input_formatter.dart';
import '../../../transactions/presentation/widgets/wallet_picker_bottom_sheet.dart';
import '../model/wallet_view_data.dart';

class RepaymentDialog extends StatefulWidget {
  const RepaymentDialog({
    super.key,
    required this.title,
    required this.maximum,
    required this.wallets,
    required this.initialWalletId,
    required this.onSave,
    this.initialAmount,
  });

  final String title;
  final int maximum;
  final int? initialAmount;
  final Stream<List<WalletViewData>> wallets;
  final String? initialWalletId;
  final Future<void> Function(int amount, String walletId) onSave;

  @override
  State<RepaymentDialog> createState() => _RepaymentDialogState();
}

class _RepaymentDialogState extends State<RepaymentDialog> {
  final _field = GlobalKey<FormFieldState<String>>();
  late String? _walletId = widget.initialWalletId;
  bool _saving = false;
  String? _error;

  int _parse(String? value) =>
      int.tryParse((value ?? '').replaceAll('.', '')) ?? 0;

  Future<void> _save(String walletId) async {
    if (_saving || !_field.currentState!.validate()) return;
    final amount = _parse(_field.currentState!.value);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(amount, walletId);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is StateError
            ? error.message
            : 'Could not save the payment. Please try again.';
      });
      return;
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  void _chooseWallet(List<WalletViewData> wallets) {
    FocusScope.of(context).unfocus();
    WalletPickerBottomSheet.show(
      context: context,
      wallets: wallets,
      selectedWalletId: _walletId,
      onWalletSelected: (id) {
        if (!mounted) return;
        setState(() {
          _walletId = id;
          _error = null;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<WalletViewData>>(
    stream: widget.wallets,
    builder: _buildDialog,
  );

  Widget _buildDialog(
    BuildContext context,
    AsyncSnapshot<List<WalletViewData>> snapshot,
  ) {
    final initial = widget.initialAmount;
    final wallets = snapshot.data ?? const <WalletViewData>[];
    final selected = wallets
        .where((wallet) => wallet.id == _walletId)
        .firstOrNull;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: _field,
              initialValue: initial == null
                  ? ''
                  : CurrencyFormatter.formatVND(initial),
              readOnly: _saving,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandSeparatorInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Amount (VND)',
                errorMaxLines: 3,
              ),
              validator: (value) {
                final amount = _parse(value);
                if (amount <= 0 || amount > widget.maximum) {
                  return 'Enter 1 to ${CurrencyFormatter.formatVND(widget.maximum)} VND';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              const Text('Could not load wallets.')
            else if (!snapshot.hasData)
              const LinearProgressIndicator()
            else if (wallets.isEmpty)
              const Text('Active wallet not found')
            else
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Wallet'),
                subtitle: Text(
                  selected == null
                      ? 'Select a wallet'
                      : selected.isArchived
                      ? '${selected.name} (archived)'
                      : selected.name,
                ),
                leading: Icon(
                  selected?.icon ?? Icons.account_balance_wallet_outlined,
                  color: selected?.color,
                ),
                trailing: const Icon(Icons.expand_more),
                onTap: _saving ? null : () => _chooseWallet(wallets),
              ),
            if (_error != null && selected != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving || selected == null
                ? null
                : () => _save(selected.id),
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}
