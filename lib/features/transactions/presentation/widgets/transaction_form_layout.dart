import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class TransactionFormLayout extends StatelessWidget {
  const TransactionFormLayout({
    super.key,
    required this.formKey,
    required this.submit,
    required this.children,
  });
  final GlobalKey<FormState> formKey;
  final Widget submit;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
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
              children: children,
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
}
