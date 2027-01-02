import 'package:my_wallet/app.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/transactions/presentation/form/add_transaction_page.dart';
import 'package:my_wallet/features/transactions/presentation/widgets/amount_section.dart';
import 'package:my_wallet/features/transactions/presentation/widgets/date_section.dart';

void main() {
  late AppDatabase db;
  final now = DateTime.now();

  setUp(() async {
    await getIt.reset();
    db = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: db);
  });

  tearDown(() async {
    await getIt.reset();
    await db.close();
  });

  Future<void> seed() async {
    for (final name in ['Archived', 'Cash']) {
      await db.walletDao.insertWallet(
        WalletsCompanion.insert(
          id: name,
          name: name,
          iconCode: 1,
          isArchived: Value(name == 'Archived'),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    for (final type in [CategoryType.expense, CategoryType.income]) {
      await db.categoryDao.insertCategory(
        CategoriesCompanion.insert(
          id: type.name,
          name: type == CategoryType.expense ? 'Food' : 'Salary',
          type: type.name,
          iconCode: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  Future<void> openForm(
    WidgetTester tester, {
    Size size = const Size(360, 740),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(body: Text('Home')),
        initialRoute: '/add',
        routes: {'/add': (_) => const AddTransactionPage()},
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  final amount = find.descendant(
    of: find.byType(AmountSection),
    matching: find.byType(TextFormField),
  );

  testWidgets('save stays above keyboard on compact screens', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.reset);
    await seed();
    await openForm(tester, size: const Size(320, 640));
    final save = find.text('Save Transaction');
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(save).dy, lessThan(360));
  });
  testWidgets('adding an expense keeps income filter and offers detail', (
    tester,
  ) async {
    await seed();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tap(tester, 'Transactions');
    await tap(tester, 'Filters');
    await tap(tester, 'Income');
    await tap(tester, 'Apply filters');
    await tester.tap(find.byTooltip('Add transaction'));
    await tester.pumpAndSettle();
    await tester.enterText(amount, '5000');
    await tap(tester, 'Select a category');
    await tap(tester, 'Food');
    await tap(tester, 'Select a wallet');
    await tap(tester, 'Cash');
    await tap(tester, 'Save Transaction');
    expect(find.text('No matching transactions'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
    await tap(tester, 'View');
    expect(find.text('Food'), findsWidgets);
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    expect(find.text('No matching transactions'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('requires explicit choices and excludes archived wallets', (
    tester,
  ) async {
    await seed();
    await openForm(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(
      tester.getTopLeft(amount).dy,
      lessThan(tester.getTopLeft(find.text('Select a category')).dy),
    );
    expect(find.text('Select a wallet'), findsOneWidget);
    await tester.enterText(amount, '0');
    await tap(tester, 'Save Transaction');
    expect(find.text('Amount must be greater than 0'), findsOneWidget);
    expect(find.text('Choose a category to continue.'), findsOneWidget);
    expect(find.text('Choose a wallet to continue.'), findsOneWidget);
    await tap(tester, 'Select a wallet');
    expect(find.text('Archived'), findsNothing);
    await tap(tester, 'Cash');
    expect(find.text('Choose a wallet to continue.'), findsNothing);
    await tester.enterText(amount, '45000');
    await tap(tester, 'Save Transaction');
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  testWidgets('switching types clears only an incompatible category', (
    tester,
  ) async {
    await seed();
    await openForm(tester);
    await tester.enterText(amount, '45000');
    await tap(tester, 'Select a category');
    await tap(tester, 'Food');
    await tap(tester, 'Select a wallet');
    await tap(tester, 'Cash');
    await tap(tester, 'Expense');
    expect(find.text('Food'), findsOneWidget);
    await tap(tester, 'Loan');
    expect(find.text('Add loan category'), findsOneWidget);
    expect(find.text('Food'), findsNothing);
    await tap(tester, 'Save Transaction');
    expect(await db.select(db.transactions).get(), isEmpty);
    await tap(tester, 'Income');
    expect(find.text('45.000'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    await tap(tester, 'Select a category');
    expect(find.text('Food'), findsNothing);
    await tap(tester, 'Salary');
    final previous = DateTime(now.year, now.month - 1, 10);
    tester
        .widget<DateSection>(find.byType(DateSection))
        .onDateChanged(previous);
    await tester.pump();
    await tap(tester, 'Save Transaction');
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Home'), findsOneWidget);
    final entry = await db.select(db.transactions).getSingle();
    expect(entry.transactionDate, previous);
    expect(entry.amount, 45000);
    expect(entry.note, isNull);
    expect(entry.categoryId, 'income');
    expect(entry.walletId, 'Cash');
    expect((await db.walletDao.getWalletById('Cash'))!.balance, 45000);
  });

  testWidgets(
    'first entry can create missing options without losing the draft',
    (tester) async {
      await openForm(tester);
      await tester.enterText(amount, '12000');
      await tap(tester, 'Add expense category');
      await tester.enterText(find.byType(TextFormField), 'Lunch');
      await tap(tester, 'Create category');
      await tester.pump(const Duration(seconds: 4));
      await tap(tester, 'Select a category');
      await tap(tester, 'Lunch');
      await tap(tester, 'Add wallet');
      await tester.enterText(find.byType(TextFormField), 'Pocket');
      await tap(tester, 'Create Wallet');
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('12.000'), findsOneWidget);
      expect(find.text('Lunch'), findsOneWidget);
      await tap(tester, 'Select a wallet');
      await tap(tester, 'Pocket');
      await tap(tester, 'Save Transaction');
      await tester.pump(const Duration(seconds: 4));
      expect((await db.select(db.wallets).getSingle()).balance, -12000);
      expect((await db.select(db.transactions).getSingle()).amount, 12000);
    },
  );
}
