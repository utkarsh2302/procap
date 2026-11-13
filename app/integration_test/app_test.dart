import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:procap/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app launches on a device', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    expect(find.text('ProCap'), findsOneWidget);
  });
}
