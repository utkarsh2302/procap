import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/post.dart';
import 'package:procap/features/profile/profile.dart';
import 'package:procap/features/verification/verified_name.dart';
import 'package:procap/l10n/app_localizations.dart';

void main() {
  Future<void> pumpName(WidgetTester tester, {required bool verified}) => tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate],
        home: Scaffold(body: VerifiedName('Asha Sharma', verified: verified)),
      ));

  testWidgets('a verified person has the tick next to their name, read out as RERA verified', (tester) async {
    await pumpName(tester, verified: true);

    expect(find.text('Asha Sharma'), findsOneWidget);
    expect(find.byIcon(Icons.verified), findsOneWidget);
    expect(find.bySemanticsLabel('RERA verified'), findsOneWidget);
  });

  testWidgets('everyone else has only their name', (tester) async {
    await pumpName(tester, verified: false);

    expect(find.byIcon(Icons.verified), findsNothing);
  });

  test('posts and profiles carry the tick from the database', () {
    final post = Post.fromRow({
      'id': 'p1',
      'body': 'New project',
      'photos': <dynamic>[],
      'created_at': '2026-11-15T06:00:00Z',
      'like_count': 0,
      'comment_count': 0,
      'author': {'id': 'a1', 'full_name': 'Asha Sharma', 'avatar_path': null, 'verified': true},
      'my_like': <dynamic>[],
      'tags': <dynamic>[],
    }, photoUrl: (path) => path);
    expect(post.authorVerified, isTrue);
    expect(post.withLike(true).authorVerified, isTrue, reason: 'a liked post keeps its author\'s tick');

    final profile = Profile.fromRow({
      'id': 'a1',
      'full_name': 'Asha Sharma',
      'city': 'jaipur',
      'skills': <dynamic>[],
      'verified': true,
    });
    expect(profile.verified, isTrue);
  });
}
