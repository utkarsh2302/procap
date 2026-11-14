// Account deletion and data export through the app's repository against the local Supabase.
@Tags(['api'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/profile/profile_repository.dart';

import 'test_people.dart';

void main() {
  test('Download my data has the person\'s rows; deleting hides them at once; restoring brings them back', () async {
    final asha = await signUp('AshaAccount');
    final ravi = await signUp('RaviAccount');
    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'My listing');
    final profiles = ProfileRepository(asha.client);

    final data = jsonDecode(await profiles.exportMyData()) as Map<String, dynamic>;
    expect((data['profile'] as Map<String, dynamic>)['full_name'], 'AshaAccount');
    expect((data['posts'] as List<dynamic>).single, containsPair('body', 'My listing'));

    await profiles.deleteMyAccount();
    expect(await profiles.myAccountDeletedAt(), isNotNull);
    expect((await FeedRepository(ravi.client).fetchPage()).where((post) => post.authorId == asha.id), isEmpty);

    await profiles.restoreMyAccount();
    expect(await profiles.myAccountDeletedAt(), isNull);
    expect((await FeedRepository(ravi.client).fetchPage()).where((post) => post.authorId == asha.id), hasLength(1));
  });
}
