import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:primajasa_app/presentation/screens/auth/forgot_password_screen.dart';
import 'package:primajasa_app/presentation/screens/auth/reset_password_screen.dart';

void main() {
  testWidgets('ForgotPasswordScreen renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ForgotPasswordScreen(),
      ),
    );

    expect(find.text('Lupa Kata Sandi'), findsOneWidget);
    expect(find.text('Kirim Link Reset'), findsOneWidget);
  });

  testWidgets('ResetPasswordScreen renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResetPasswordScreen(
          email: 'test@example.com',
          token: 'sample-token',
        ),
      ),
    );

    expect(find.text('Reset Kata Sandi'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });
}
