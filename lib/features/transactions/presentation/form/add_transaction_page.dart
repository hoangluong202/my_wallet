import 'package:flutter/material.dart';
import 'package:my_wallet/features/transactions/presentation/form/category_selector.dart';
import '../../../../core/widgets/header/detail_header.dart';
import '../../../../core/widgets/notification_widget.dart';
import '../../../../core/di/injector.dart';
import '../viewmodel/transactions_viewmodel.dart';
import '../../../categories/presentation/list/categories_viewmodel.dart';
import '../../../wallets/presentation/list/wallets_viewmodel.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/form/add_category_page.dart';
import '../../../wallets/presentation/form/wallet_form_page.dart';
import '../controllers/add_transaction_controller.dart';
import '../widgets/transaction_type_selector.dart';
import '../widgets/amount_section.dart';
import '../widgets/wallet_section.dart';
import '../widgets/date_section.dart';
import '../widgets/note_section.dart';
import '../widgets/submit_button.dart';
import '../widgets/form_card_section.dart';
import '../constants/form_constants.dart';

class AddTransactionPage extends StatefulWidget {
  const AddTransactionPage({super.key});

  @override
  State<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _amountController;
  late TextEditingController _noteController;

  late final AddTransactionController _controller;
  late Future<void> _options;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();

    _amountController = TextEditingController();
    _noteController = TextEditingController();

    _controller = AddTransactionController(
      transactionViewModel: getIt<TransactionsViewModel>(),
      categoriesViewModel: getIt<CategoriesViewModel>(),
      walletsViewModel: getIt<WalletsViewModel>(),
    );

    _options = _controller.loadInitialData();
  }

  void _reloadOptions() {
    setState(() {
      _options = _controller.loadInitialData();
    });
  }

  Future<void> _createOption(Widget page) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (mounted && created == true) _reloadOptions();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: FutureBuilder<void>(
                future: _options,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Could not load categories and wallets.'),
                          TextButton(
                            onPressed: _reloadOptions,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    );
                  }
                  return AbsorbPointer(
                    absorbing: _controller.isSubmitting,
                    child: _buildForm(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return DetailHeader(
      title: FormConstants.pageTitle,
      onBack: () => Navigator.pop(context),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(
        horizontal: FormConstants.formHorizontalPadding,
        vertical: FormConstants.formVerticalPadding,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCategoryTypeSelector(),
            const SizedBox(height: FormConstants.sectionSpacing),
            _buildFormCard(),
            const SizedBox(height: 20),
            _buildSubmitButton(),
            const SizedBox(height: FormConstants.buttonBottomSpacing),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTypeSelector() {
    return TransactionTypeSelector(
      selectedType: _controller.formState.selectedType,
      onTypeChanged: _onTypeChanged,
    );
  }

  Widget _buildFormCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FormConstants.cardBorderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: FormConstants.cardShadowOpacity,
            ),
            blurRadius: FormConstants.cardShadowBlurRadius,
            offset: const Offset(0, FormConstants.cardElevation),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildAmountSection(),
          _buildDivider(),

          _buildCategorySection(),
          _buildDivider(),

          _buildWalletSection(),
          _buildDivider(),

          _buildDateSection(),
          _buildDivider(),

          _buildNoteSection(),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(height: 1, color: Colors.grey.shade200);
  }

  Widget _buildPicker({required Widget child, required String? error}) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          child,
          if (_showErrors && error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategorySection() {
    final categories = _controller.filteredCategories;
    final state = _controller.formState;
    return _buildPicker(
      error: _controller.hasValidCategory
          ? null
          : 'Choose a category to continue.',
      child: categories.isEmpty
          ? OutlinedButton.icon(
              onPressed: () => _createOption(
                AddCategoryPage(preselectedType: state.selectedType),
              ),
              icon: const Icon(Icons.add),
              label: Text('Add ${state.selectedType.name} category'),
            )
          : CategorySelector(
              categories: categories,
              selectedId: state.selectedCategoryId,
              onSelected: _onCategorySelected,
              showLabel: true,
            ),
    );
  }

  Widget _buildAmountSection() {
    return FormCardSection(
      title: FormConstants.amountLabel,
      icon: Icons.payments_outlined,
      child: AmountSection(
        controller: _amountController,
        onChanged: (value) {
          _controller.updateAmount(value);
        },
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SubmitButton(
      onPressed: _controller.isSubmitting ? null : _submitForm,
      label: _controller.isSubmitting
          ? FormConstants.savingButtonLabel
          : FormConstants.saveButtonLabel,
    );
  }

  Widget _buildWalletSection() {
    return _buildPicker(
      error: _controller.selectedWallet == null
          ? 'Choose a wallet to continue.'
          : null,
      child: _controller.allWallets.isEmpty
          ? OutlinedButton.icon(
              onPressed: () => _createOption(const AddWalletPage()),
              icon: const Icon(Icons.add),
              label: const Text('Add wallet'),
            )
          : WalletSection(
              wallets: _controller.allWallets,
              selectedWalletId: _controller.formState.selectedWalletId,
              onSelected: _onWalletChanged,
              showLabel: true,
            ),
    );
  }

  Widget _buildDateSection() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: DateSection(
        selectedDate: _controller.formState.selectedDate,
        onDateChanged: _onDateChanged,
        showLabel: true,
      ),
    );
  }

  Widget _buildNoteSection() {
    return FormCardSection(
      title: FormConstants.noteLabel,
      icon: Icons.notes_outlined,
      child: NoteSection(
        controller: _noteController,
        onChanged: _controller.updateNote,
      ),
    );
  }

  // Event handlers
  void _onCategorySelected(String categoryId) {
    setState(() {
      _controller.updateSelectedCategory(categoryId);
    });
  }

  void _onDateChanged(DateTime date) {
    setState(() {
      _controller.updateSelectedDate(date);
    });
  }

  void _onTypeChanged(CategoryType type) {
    setState(() {
      _controller.updateTransactionType(type);
    });
  }

  void _onWalletChanged(String walletId) {
    setState(() {
      _controller.updateSelectedWallet(walletId);
    });
  }

  Future<void> _submitForm() async {
    // Prevent double submission
    if (_controller.isSubmitting) return;

    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || !_controller.validateForm()) {
      setState(() => _showErrors = true);
      return;
    }

    try {
      final submission = _controller.submitTransaction();
      setState(() {});
      await submission;

      if (mounted) {
        SuccessNotification.show(
          context: context,
          message: FormConstants.successMessage,
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ErrorNotification.show(
          context: context,
          message: '${FormConstants.errorMessagePrefix}: $e',
        );
      }
    } finally {
      if (mounted) setState(() {});
    }
  }
}
