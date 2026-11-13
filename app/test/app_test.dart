import 'package:flutter_test/flutter_test.dart';
import 'package:procap/main.dart';

void main() {
  testWidgets('app starts and shows its name', (tester) async {
    await tester.pumpWidget(const ProCapApp());

    expect(find.text('ProCap'), findsOneWidget);
  });
}
