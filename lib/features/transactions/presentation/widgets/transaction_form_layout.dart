import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class TransactionFormLayout extends StatelessWidget {
  const TransactionFormLayout({
    super.key,
    required this.formKey,
    required this.submit,
    required this.typeSelector,
    required this.amount,
    required this.children,
  });
  final GlobalKey<FormState> formKey;
  final Widget submit, typeSelector, amount;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.inset,
              vertical: AppTheme.gap,
            ),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  typeSelector,
                  const SizedBox(height: 12),
                  _panel(context, [amount]),
                  const SizedBox(height: 12),
                  _panel(context, children),
                ],
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.inset,
          vertical: AppTheme.gap,
        ),
        child: submit,
      ),
    ],
  );

  Widget _panel(BuildContext context, List<Widget> fields) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: fields,
    ),
  );
}
