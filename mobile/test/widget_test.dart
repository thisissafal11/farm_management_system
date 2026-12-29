import 'package:farm_management_system/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Sign in requires credentials', (tester) async {
    await tester.pumpWidget(const FarmApp());
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter an email address'), findsOneWidget);
    expect(find.text('Enter a password'), findsOneWidget);
  });
}
