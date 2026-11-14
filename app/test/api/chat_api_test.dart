// Chat against the local Supabase, including its Realtime server: live delivery to members only.
@Tags(['api'])
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/random_uuid.dart';
import 'package:procap/features/chat/chat_message.dart';
import 'package:procap/features/chat/chat_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_people.dart';

void main() {
  test('a message reaches the other member live, is saved once when retried, and shows in both chat lists', () async {
    final asha = await signUp('AshaChat');
    final ravi = await signUp('RaviChat');
    final ashaChats = ChatRepository(asha.client);
    final raviChats = ChatRepository(ravi.client);

    final conversationId = await ashaChats.startDirectChat(ravi.id);
    expect(await raviChats.startDirectChat(asha.id), conversationId);
    expect((await raviChats.fetchPartner(conversationId, ravi.id))?.name, 'AshaChat');

    final connected = Completer<void>();
    final received = Completer<ChatMessage>();
    final close = raviChats.openLiveChat(
      conversationId,
      onMessage: received.complete,
      onConnected: () => connected.isCompleted ? null : connected.complete(),
    );
    addTearDown(close);
    await connected.future.timeout(const Duration(seconds: 10));

    final message = ChatMessage(
      id: randomUuid(),
      conversationId: conversationId,
      senderId: asha.id,
      body: 'Is plot 42 still available?',
      createdAt: DateTime.now().toUtc(),
    );
    await ashaChats.send(message);
    await ashaChats.send(message); // a retry after a dropped connection

    final live = await received.future.timeout(const Duration(seconds: 10));
    expect((live.id, live.body, live.senderId), (message.id, message.body, asha.id));
    expect((await raviChats.fetchMessages(conversationId)).map((saved) => saved.id), [message.id]);
    expect((await raviChats.fetchChats()).single.lastMessagePreview, 'Is plot 42 still available?');
    expect((await ashaChats.fetchChats()).single.otherName, 'RaviChat');
  });

  test('someone outside a chat cannot join its live channel', () async {
    final asha = await signUp('AshaPrivate');
    final ravi = await signUp('RaviPrivate');
    final neha = await signUp('NehaOutsider');
    final conversationId = await ChatRepository(asha.client).startDirectChat(ravi.id);

    final outcome = Completer<RealtimeSubscribeStatus>();
    final channel = neha.client.channel('conversation:$conversationId', opts: const RealtimeChannelConfig(private: true));
    channel.subscribe((status, error) => outcome.isCompleted ? null : outcome.complete(status));
    addTearDown(() => neha.client.removeChannel(channel));

    expect(await outcome.future.timeout(const Duration(seconds: 10)), isNot(RealtimeSubscribeStatus.subscribed));
  });
}
