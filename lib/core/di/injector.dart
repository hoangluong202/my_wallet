import '../../features/backup/data/backup_files.dart';
import '../../features/backup/data/backup_repository.dart';
import '../../features/backup/presentation/backup_viewmodel.dart';
import 'package:get_it/get_it.dart';
import 'package:my_wallet/features/wallets/presentation/form/transfer_money_viewmodel.dart';
import '../../database/app_database.dart';
import '../../features/wallets/data/repositories/wallet_repository_impl.dart';
import '../../features/wallets/data/repositories/wallet_repository.dart';
import '../../features/wallets/presentation/list/wallets_viewmodel.dart';
import '../../features/wallets/data/repositories/debt_repository.dart';
import '../../features/wallets/data/repositories/debt_repository_impl.dart';
import '../../features/wallets/presentation/list/debt_loans_viewmodel.dart';
import '../../features/transactions/presentation/viewmodel/transactions_viewmodel.dart';
import '../../features/categories/presentation/list/categories_viewmodel.dart';
import '../../features/transactions/data/repositories/transaction_repository.dart';
import '../../features/transactions/data/repositories/transaction_repository_impl.dart';
import '../../features/categories/data/repositories/categories_repository.dart';
import '../../features/categories/data/repositories/categories_repository_impl.dart';
import '../../features/budget/data/repositories/budget_repository.dart';
import '../../features/budget/data/repositories/budget_repository_impl.dart';
import '../../features/budget/presentation/viewmodel/budget_viewmodel.dart';

final getIt = GetIt.instance;

Future<void> setupDependencies({AppDatabase? database}) async {
  // ============================================
  // LAYER 1: CORE - Infrastructure
  // ============================================

  if (database == null) {
    getIt.registerLazySingleton<AppDatabase>(() => AppDatabase());
  } else {
    getIt.registerSingleton<AppDatabase>(database);
  }

  // ============================================
  // LAYER 2: DATA - Repositories
  // ============================================

  getIt.registerLazySingleton(() => BackupRepository(getIt<AppDatabase>()));
  getIt.registerLazySingleton(() => BackupFiles());
  getIt.registerFactory(() => BackupViewModel(getIt(), getIt()));

  getIt.registerLazySingleton<WalletRepository>(
    () => WalletRepositoryImpl(getIt<AppDatabase>()),
  );

  getIt.registerLazySingleton<DebtRepository>(
    () => DebtRepositoryImpl(getIt<AppDatabase>()),
  );

  getIt.registerLazySingleton<TransactionRepository>(
    () => TransactionRepositoryImpl(getIt<AppDatabase>()),
  );

  getIt.registerLazySingleton<CategoriesRepository>(
    () => CategoriesRepositoryImpl(getIt<AppDatabase>()),
  );

  getIt.registerLazySingleton<BudgetRepository>(
    () => BudgetRepositoryImpl(getIt<AppDatabase>()),
  );

  // ============================================
  // LAYER 3: PRESENTATION - ViewModels
  // ============================================
  getIt.registerFactory<WalletsViewModel>(
    () => WalletsViewModel(getIt<WalletRepository>()),
  );

  getIt.registerFactory<DebtLoansViewModel>(
    () =>
        DebtLoansViewModel(getIt<DebtRepository>(), getIt<WalletRepository>()),
  );

  getIt.registerFactory<TransactionsViewModel>(
    () => TransactionsViewModel(getIt<TransactionRepository>()),
  );

  getIt.registerFactory<CategoriesViewModel>(
    () => CategoriesViewModel(getIt<CategoriesRepository>()),
  );

  getIt.registerFactory<BudgetViewModel>(
    () => BudgetViewModel(
      getIt<BudgetRepository>(),
      getIt<CategoriesRepository>(),
      getIt<TransactionRepository>(),
    ),
  );

  getIt.registerFactory<TransferMoneyViewModel>(
    () => TransferMoneyViewModel(walletRepo: getIt<WalletRepository>()),
  );
}
