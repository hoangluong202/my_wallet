import '../viewmodel/transactions_viewmodel.dart';
import '../../../categories/presentation/list/categories_viewmodel.dart';
import '../../../wallets/presentation/list/wallets_viewmodel.dart';
import '../../../categories/domain/category.dart';
import '../form/transaction_form_state.dart';
import '../../../categories/presentation/model/category_view_data.dart';
import '../../../wallets/presentation/model/wallet_view_data.dart';
import '../form/transaction_payload.dart';

class AddTransactionController {
  final TransactionsViewModel _transactionViewModel;
  final CategoriesViewModel _categoriesViewModel;
  final WalletsViewModel _walletsViewModel;

  TransactionFormState _formState;
  List<CategoryViewData> _allCategories = [];
  List<WalletViewData> _allWallets = [];
  bool _isSubmitting = false;

  AddTransactionController({
    required TransactionsViewModel transactionViewModel,
    required CategoriesViewModel categoriesViewModel,
    required WalletsViewModel walletsViewModel,
  }) : _transactionViewModel = transactionViewModel,
       _categoriesViewModel = categoriesViewModel,
       _walletsViewModel = walletsViewModel,
       _formState = TransactionFormState.initial();

  // Getters
  TransactionFormState get formState => _formState;
  List<CategoryViewData> get allCategories => _allCategories;
  List<WalletViewData> get allWallets => _allWallets;
  bool get isSubmitting => _isSubmitting;

  List<CategoryViewData> get filteredCategories {
    return _allCategories
        .where((cat) => cat.type == _formState.selectedType)
        .toList();
  }

  WalletViewData? get selectedWallet {
    return _allWallets
        .where((w) => w.id == _formState.selectedWalletId)
        .firstOrNull;
  }

  // Initialize data
  Future<void> loadInitialData() async {
    final (categories, wallets) = await (
      _categoriesViewModel.loadCategories,
      _walletsViewModel.loadWallets,
    ).wait;

    _allCategories = categories.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _allWallets = wallets.where((wallet) => !wallet.isArchived).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  void updateAmount(String amount) {
    _formState = _formState.copyWith(amount: amount);
  }

  void updateNote(String note) {
    _formState = _formState.copyWith(note: note);
  }

  void updateSelectedCategory(String categoryId) {
    _formState = _formState.copyWith(selectedCategoryId: categoryId);
  }

  void updateSelectedWallet(String walletId) {
    _formState = _formState.copyWith(selectedWalletId: walletId);
  }

  void updateSelectedDate(DateTime date) {
    _formState = _formState.copyWith(selectedDate: date);
  }

  void updateTransactionType(CategoryType type) {
    _formState = _formState.copyWith(selectedType: type);
  }

  bool get hasValidCategory => filteredCategories.any(
    (category) => category.id == _formState.selectedCategoryId,
  );

  bool validateForm() {
    return _formState.isValid && hasValidCategory && selectedWallet != null;
  }

  // Submit transaction
  Future<String> submitTransaction() async {
    if (!validateForm()) {
      throw Exception('Form is not valid');
    }

    _isSubmitting = true;

    try {
      final transaction = TransactionPayload.fromFormState(_formState);
      return await _transactionViewModel.addTransaction(transaction);
    } finally {
      _isSubmitting = false;
    }
  }

  void dispose() {
    _categoriesViewModel.dispose();
    _walletsViewModel.dispose();
  }
}
