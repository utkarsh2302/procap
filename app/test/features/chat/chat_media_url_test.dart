import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/chat/chat_media.dart';
import 'package:procap/features/chat/chat_repository.dart';

import '../../support/fake_chat_repository.dart';

class _SlowSigning extends FakeChatRepository {
  final signed = Completer<String>();
  int calls = 0;

  @override
  Future<String> mediaUrl(String path) {
    calls++;
    return signed.future;
  }
}

void main() {
  test('a link signed after its bubble scrolled away finishes quietly', () async {
    final chats = _SlowSigning();
    final container = ProviderContainer(overrides: [chatRepositoryProvider.overrideWithValue(chats)]);
    addTearDown(container.dispose);
    final bubble = container.listen(chatMediaUrlProvider('chat/photo.jpg'), (_, _) {});
    await Future<void>.delayed(Duration.zero);
    bubble.close();
    await Future<void>.delayed(Duration.zero);

    chats.signed.complete('https://signed.example/photo.jpg');
    await Future<void>.delayed(Duration.zero);
  });

  test('a signed link is reused when the bubble comes back', () async {
    final chats = _SlowSigning()..signed.complete('https://signed.example/photo.jpg');
    final container = ProviderContainer(overrides: [chatRepositoryProvider.overrideWithValue(chats)]);
    addTearDown(container.dispose);

    final first = container.listen(chatMediaUrlProvider('chat/photo.jpg'), (_, _) {});
    await container.read(chatMediaUrlProvider('chat/photo.jpg').future);
    first.close();
    await Future<void>.delayed(Duration.zero);
    final again = container.listen(chatMediaUrlProvider('chat/photo.jpg'), (_, _) {});
    addTearDown(again.close);
    await container.read(chatMediaUrlProvider('chat/photo.jpg').future);

    expect(chats.calls, 1);
  });
}
