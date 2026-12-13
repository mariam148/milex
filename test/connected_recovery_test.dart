import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:milex/screens/connected_recovery_screen.dart';

void main() {
  testWidgets('Recovery rejects an invalid email before sending', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ConnectedRecoveryScreen()));
    await tester.enterText(find.byType(TextField), 'not-an-email');
    await tester.tap(find.text('Send recovery link'));
    await tester.pump();
    expect(find.text('Enter a valid email.'), findsOneWidget);
  });

  testWidgets('Password reset rejects mismatched passwords', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ConnectedNewPasswordScreen()),
    );
    await tester.enterText(find.byType(TextField).first, 'StrongPass9');
    await tester.enterText(find.byType(TextField).last, 'DifferentPass9');
    await tester.tap(find.text('Reset password'));
    await tester.pump();
    expect(find.textContaining('Passwords must match'), findsOneWidget);
  });
}
