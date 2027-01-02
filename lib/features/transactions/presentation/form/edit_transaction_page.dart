import '../widgets/transaction_form_layout.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/header/detail_header.dart';
import '../../../../core/widgets/notification_widget.dart';
import '../../../../core/di/injector.dart';
import '../widgets/amount_section.dart';
import '../widgets/submit_button.dart';
import '../widgets/form_card_section.dart';
import '../viewmodel/transactions_viewmodel.dart';
import '../../../categories/presentation/list/categories_viewmodel.dart';
import '../../../wallets/presentation/list/wallets_viewmodel.dart';
import '../../presentation/model/transaction_view_data.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../../../wallets/presentation/model/wallet_view_data.dart';
import 'transaction_form_state.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/constants/category_icons.dart';
import '../../../categories/presentation/helpers/label.dart';
import 'transaction_payload.dart';
import 'category_selector.dart';
import '../widgets/wallet_section.dart';
import '../widgets/date_section.dart';

class EditTransactionPage extends StatefulWidget {
  final TransactionViewData transaction;

  const EditTransactionPage({super.key, required this.transaction});

  @override
  State<EditTransactionPage> createState() => _EditTransactionPageState();
}

class _EditTransactionPageState extends State<EditTransactionPage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _amountController;
  late TextEditingController _noteController;

  late TransactionsViewModel _transactionViewModel;
  late CategoriesViewModel _categoriesViewModel;
  late WalletsViewModel _walletsViewModel;

  late TransactionFormState _formState;

  @override
  void initState() {
    super.initState();

    _amountController = TextEditingController(
      text: _formatAmount(widget.transaction.amount),
    );
    _noteController = TextEditingController(
      text: widget.transaction.note ?? '',
    );

    _transactionViewModel = getIt<TransactionsViewModel>();
    _categoriesViewModel = getIt<CategoriesViewModel>();
    _walletsViewModel = getIt<WalletsViewModel>();

    _formState = TransactionFormState(
      selectedType: widget.transaction.category.type,
      selectedCategoryId: widget.transaction.category.id,
      selectedWalletId: widget.transaction.wallet.id,
      selectedDate: widget.transaction.transactionDate,
      amount: _formatAmount(widget.transaction.amount),
      note: widget.transaction.note ?? '',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,

      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildForm()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return DetailHeader(
      title: 'Edit Transaction',
      onBack: () => Navigator.pop(context),
    );
  }

  Widget _buildForm() {
    return TransactionFormLayout(
      formKey: _formKey,
      submit: _buildSubmitButton(),
      typeSelector: _buildCategoryTypeSelector(
        widget.transaction.category.type,
      ),
      amount: _buildAmountSection(),
      children: [
        _buildCategorySection(),
        const Divider(),
        _buildWalletSection(),
        const Divider(),
        _buildDateSection(),
        const Divider(),
        _buildNoteSection(),
      ],
    );
  }

  Widget _buildCategoryTypeSelector(CategoryType type) {
    final label = LabelHelper.getCategoryLabel(type);
    final icon = CategoryTypeIcons.typeIcons[type]!;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon.icon, color: icon.color),
      title: Text(label),
      trailing: const Icon(Icons.lock_outline, size: 18),
    );
  }

  Widget _buildCategorySection() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: StreamBuilder<List<CategoryViewData>>(
        stream: _categoriesViewModel.categoriesStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator(),
              ),
            );
          }

          if (snapshot.hasError) {
            return Text(
              'Error loading categories',
              style: TextStyle(color: Colors.red, fontSize: 14),
            );
          }

          final categories = snapshot.data ?? [];
          final filteredCategories = categories
              .where((cat) => cat.type == _formState.selectedType)
              .toList();

          return CategorySelector(
            categories: filteredCategories,
            selectedId: _formState.selectedCategoryId,
            onSelected: _onCategoryChanged,
            showLabel: true,
          );
        },
      ),
    );
  }

  void _onCategoryChanged(String categoryId) {
    setState(() {
      _formState = _formState.copyWith(selectedCategoryId: categoryId);
    });
  }

  Widget _buildAmountSection() {
    return FormCardSection(
      title: 'Amount',
      icon: Icons.payments_outlined,
      child: AmountSection(
        controller: _amountController,
        onChanged: (value) {
          _formState = _formState.copyWith(amount: value);
        },
      ),
    );
  }

  Widget _buildWalletSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: StreamBuilder<List<WalletViewData>>(
        stream: _walletsViewModel.walletsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator(),
              ),
            );
          }

          if (snapshot.hasError) {
            return Text(
              'Error loading wallets',
              style: TextStyle(color: Colors.red, fontSize: 14),
            );
          }

          final wallets = snapshot.data ?? [];

          return WalletSection(
            wallets: wallets,
            originalWalletId: widget.transaction.wallet.id,
            selectedWalletId: _formState.selectedWalletId,
            onSelected: _onWalletChanged,
            showLabel: true,
          );
        },
      ),
    );
  }

  void _onWalletChanged(String walletId) {
    setState(() {
      _formState = _formState.copyWith(selectedWalletId: walletId);
    });
  }

  Widget _buildDateSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: DateSection(
        selectedDate: _formState.selectedDate,
        onDateChanged: (date) {
          setState(() {
            _formState = _formState.copyWith(selectedDate: date);
          });
        },
        showLabel: true,
      ),
    );
  }

  Widget _buildNoteSection() {
    return FormCardSection(
      title: 'Note',
      icon: Icons.notes_outlined,
      child: TextFormField(
        controller: _noteController,
        maxLines: 3,
        decoration: InputDecoration(
          hintText: 'Add a note (optional)',
          hintStyle: TextStyle(fontSize: 14, color: Colors.grey.shade400),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
        onChanged: (value) {
          _formState = _formState.copyWith(note: value);
        },
      ),
    );
  }

  bool _saving = false;
  Widget _buildSubmitButton() => SubmitButton(
    onPressed: _saving ? null : _submitForm,
    label: _saving ? 'Saving...' : 'Save Transaction',
  );
  Future<void> _submitForm() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_formState.isValid) return;

    setState(() => _saving = true);
    try {
      final transaction = TransactionPayload(
        id: widget.transaction.id,
        categoryId: _formState.selectedCategoryId!,
        walletId: _formState.selectedWalletId!,
        amount: _parseAmount(_formState.amount),
        transactionDate: _formState.selectedDate,
        note: _formState.note.isEmpty ? null : _formState.note,
        createdAt: widget.transaction.createdAt,
        updatedAt: DateTime.now(),
      );

      await _transactionViewModel.updateTransaction(transaction);

      if (mounted) {
        SuccessNotification.show(
          context: context,
          message: 'Transaction updated successfully!',
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ErrorNotification.show(
          context: context,
          message: 'Error: $e',
          duration: const Duration(seconds: 10),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  //TODO: REMOVE
  String _formatAmount(int amount) {
    final formatter = NumberFormat('#,##0', 'vi_VN');
    return formatter.format(amount).replaceAll(',', '.');
  }

  int _parseAmount(String formatted) {
    final cleaned = formatted.replaceAll('.', '').replaceAll(',', '');
    return int.tryParse(cleaned) ?? 0;
  }
}
