import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:primajasa_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Primajasa app smoke test', (tester) async {
    app.main();

    await tester.pumpAndSettle(
      const Duration(seconds: 10),
    );

    expect(
      find.text('Masuk'),
      findsWidgets,
    );
  });
}