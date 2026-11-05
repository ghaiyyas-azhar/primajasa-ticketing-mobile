import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:primajasa_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Primajasa app smoke test', (tester) async {
    app.main();
    await tester.pump();

    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      final loginVisible = find.text('Masuk').evaluate().isNotEmpty;
      final homeVisible = find.text('Cari Tiket Bus').evaluate().isNotEmpty;
      if (loginVisible || homeVisible) break;
    }

    final loginVisible = find.text('Masuk').evaluate().isNotEmpty;
    final homeVisible = find.text('Cari Tiket Bus').evaluate().isNotEmpty;
    expect(loginVisible || homeVisible, isTrue,
        reason: 'Expected login or authenticated customer home screen.');


  });
}