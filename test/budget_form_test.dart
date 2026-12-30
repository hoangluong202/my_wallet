import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/budget/presentation/form/add_budget_page.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    await getIt.reset();
    database = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: database);
  });

  tearDown(() async {
    await getIt.reset();
    await database.close();
  });

  testWidgets(
    'new schedule starts in the selected month and rolls across years',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: AddBudgetPage(initialStartDate: DateTime(2026, 12))),
      );
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('Repeats monthly'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsOneWidget);
    },
  );

  testWidgets(
    'edit explains the effective period without offering ignored dates',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AddBudgetPage(
            budgetId: 'food',
            initialEstimatedAmount: 500000,
            initialStartDate: DateTime(2026, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Changes apply from this month'),
        findsOneWidget,
      );
      expect(find.text('500.000'), findsOneWidget);
      expect(find.text('Date Range'), findsNothing);
    },
  );
}
