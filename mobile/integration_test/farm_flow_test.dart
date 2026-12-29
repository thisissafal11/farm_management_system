import 'package:farm_management_system/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Register, create a farm and field, check reports and sign out', (
    tester,
  ) async {
    // Keep smoke-test data out of the persistent development database.
    expect(const String.fromEnvironment('API_URL'), 'http://10.0.2.2:18081');
    Future<void> waitFor(Finder target) async {
      for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(target, findsWidgets);
      await tester.pumpAndSettle();
    }

    Future<void> tap(String text) async {
      final target = find.text(text);
      await waitFor(target);
      await tester.ensureVisible(target.last);
      await tester.pumpAndSettle();
      await tester.tap(target.last);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const FarmApp());
    await tap('Create an account');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test Farmer');
    await tester.enterText(
      fields.at(1),
      'farmer${DateTime.now().microsecondsSinceEpoch}@example.test',
    );
    await tester.enterText(fields.at(2), 'FarmTest_2026');
    await tap('Create account');
    await tap('Add farm');
    await tester.enterText(fields.first, 'Orchard');
    await tap('Save');
    await tap('Fields');
    await tap('Add field');
    await tester.enterText(fields.first, 'North field');
    await tap('Save');
    await waitFor(find.text('North field'));
    await tester.pageBack();
    await tap('View tasks');
    await tap('Add task');
    await tester.enterText(fields.first, 'Walk the north field');
    await tap('Save');
    await waitFor(find.text('Walk the north field'));
    await tester.tap(find.byType(Checkbox));
    await waitFor(find.textContaining('Done'));
    await tester.pageBack();
    await waitFor(find.text('0 open tasks'));
    await tap('Reports');
    await waitFor(find.text('Cash flow'));
    await tester.tap(find.byTooltip('Sign out'));
    await waitFor(find.text('Welcome back'));
  });
}
