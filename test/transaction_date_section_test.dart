import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/transactions/presentation/widgets/date_section.dart';

void main() {
  for (final time in [
    DateTime(2026, 4, 10, 12, 30, 42, 123),
    DateTime(2026, 4, 10),
  ]) {
    testWidgets('changing transaction day preserves time for $time', (
      tester,
    ) async {
      DateTime? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DateSection(
              selectedDate: time,
              onDateChanged: (date) => result = date,
            ),
          ),
        ),
      );
      await tester.tap(find.text('10/04/2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(result, time.copyWith(day: 15));
    });
  }
}
