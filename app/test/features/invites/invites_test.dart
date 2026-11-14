import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/invites/invite_repository.dart';

void main() {
  test('the share code is read from the Play Store install referrer', () {
    expect(inviteCodeFromReferrer('ref=ab3cd4ef'), 'ab3cd4ef');
    expect(inviteCodeFromReferrer('utm_source=google-play&ref=ab3cd4ef'), 'ab3cd4ef');
  });

  test('referrers without a real share code give none', () {
    expect(inviteCodeFromReferrer(null), isNull);
    expect(inviteCodeFromReferrer(''), isNull);
    expect(inviteCodeFromReferrer('utm_source=google-play&utm_medium=organic'), isNull);
    expect(inviteCodeFromReferrer('ref=ABCDEFGH'), isNull, reason: 'codes are lower case');
    expect(inviteCodeFromReferrer('ref=ab3cd4e0'), isNull, reason: 'no look-alike characters');
    expect(inviteCodeFromReferrer("ref=ab3cd4ef'; drop"), isNull);
  });
}
