import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/app.dart';
import 'package:my_wallet/core/utils/currency_formatter.dart';
import 'package:my_wallet/features/wallets/presentation/list/wallets_page.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    await getIt.reset();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await setupDependencies(database: database);
  });

  tearDown(() async {
    await getIt.reset();
    await database.close();
  });

  testWidgets('Activity refreshes two current balances and opens Wallets', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final dao = database.walletDao;
    for (final name in ['Cash', 'Bank', 'Savings', 'Archived']) {
      final date = DateTime(2020, 1, name.length);
      await dao.insertWallet(
        WalletData(
          id: name,
          name: name,
          balance: 100,
          iconCode: 1,
          isArchived: name == 'Archived',
          createdAt: date,
          updatedAt: date,
        ).toCompanion(false),
      );
    }
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transactions'));
    await tester.pumpAndSettle();
    expect(find.text('Savings'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);
    expect(find.text('Cash'), findsNothing);
    expect(find.text('Archived'), findsNothing);
    await dao.updateBalance('Cash', 123456789);
    await tester.pumpAndSettle();
    expect(find.text('Bank'), findsNothing);
    expect(find.text('Savings'), findsOneWidget);
    expect(
      find.text(CurrencyFormatter.formatVNDWithSymbol(123456789)),
      findsOneWidget,
    );
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.byType(WalletsPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('app opens the local main shell without Firebase or sign-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 100));

    final exception = tester.takeException();
    expect(exception, isNull);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'Transactions opens from Home and keeps its selected period on return',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transactions'));
      await tester.pumpAndSettle();
      expect(find.text('No transactions for this month'), findsOneWidget);
      await tester.tap(find.text('Future'));
      await tester.pumpAndSettle();
      expect(find.text('No upcoming transactions'), findsOneWidget);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transactions'));
      await tester.pumpAndSettle();
      expect(find.text('No upcoming transactions'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('trends load on demand and reopen with the chosen tab', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    Future<void> tap(String title) async {
      final target = find.text(title);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(find.text('Overview', skipOffstage: false), findsNothing);
    await tap('Monthly trends');
    await tap('By category');
    await tap('Monthly trends');
    await tap('Monthly trends');
    expect(find.text('Spending by Category'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(412, 915),
  ]) {
    testWidgets('Home, Budget and Manage adapt to text scaling at $size', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.3, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpWidget(const MyApp());
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Plan budget'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Plan budget'));
        await tester.pumpAndSettle();
        expect(find.text('Budget period'), findsOneWidget);
        await tester.tap(find.text('Manage'));
        await tester.pumpAndSettle();
        expect(find.text('Wallets'), findsOneWidget);
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
