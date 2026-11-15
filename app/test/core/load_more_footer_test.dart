import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/widgets/load_more_footer.dart';
import 'package:procap/l10n/app_localizations.dart';

Future<void> _pumpFooter(WidgetTester tester, {required bool hasMore, Object? error, required VoidCallback onLoadMore}) =>
    tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: LoadMoreFooter(hasMore: hasMore, error: error, onLoadMore: onLoadMore)),
    ));

void main() {
  testWidgets('loads the next page once when built', (tester) async {
    var loads = 0;
    await _pumpFooter(tester, hasMore: true, onLoadMore: () => loads++);
    await tester.pump();
    expect(loads, 1);
  });

  testWidgets('after a failed page it waits for Try again instead of retrying on its own', (tester) async {
    var loads = 0;
    await _pumpFooter(tester, hasMore: true, error: StateError('offline'), onLoadMore: () => loads++);
    await tester.pump();
    expect(loads, 0);
    await tester.tap(find.byType(TextButton));
    expect(loads, 1);
  });

  testWidgets('shows nothing and loads nothing at the end of the list', (tester) async {
    var loads = 0;
    await _pumpFooter(tester, hasMore: false, onLoadMore: () => loads++);
    await tester.pump();
    expect(loads, 0);
    expect(find.byType(TextButton), findsNothing);
  });
}
