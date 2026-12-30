import 'package:flutter/material.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/thousand_separator_input_formatter.dart';

class RepaymentDialog extends StatefulWidget {
  const RepaymentDialog({
    super.key,
    required this.title,
    required this.maximum,
    required this.onSave,
    this.initialAmount,
  });

  final String title;
  final int maximum;
  final int? initialAmount;
  final Future<void> Function(int amount) onSave;

  @override
  State<RepaymentDialog> createState() => _RepaymentDialogState();
}

class _RepaymentDialogState extends State<RepaymentDialog> {
  final _field = GlobalKey<FormFieldState<String>>();
  bool _saving = false;
  String? _error;

  int _parse(String? value) =>
      int.tryParse((value ?? '').replaceAll('.', '')) ?? 0;

  Future<void> _save() async {
    if (_saving || !_field.currentState!.validate()) return;
    final amount = _parse(_field.currentState!.value);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(amount);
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

  @override
  Widget build(BuildContext context) {
    final initial = widget.initialAmount;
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
            if (_error != null)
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
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}
