import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/chat/chat_repository.dart';
import 'package:procap/features/groups/community_group.dart';
import 'package:procap/features/profile/profile_screen.dart';

import '../support/fake_chat_repository.dart';
import '../support/fake_connections_repository.dart';
import '../support/fake_feed_repository.dart';
import '../support/fake_groups_repository.dart';
import '../support/fake_notifications_repository.dart';
import '../support/pump_app.dart';

/// Hindi text is often longer than English: every main screen must show it on a small phone without overflowing
/// (an overflow fails the test) and without English left over.
void main() {
  const hindi = <String, Object>{'language': 'hi'};
  const ravi = 'b0000000-0000-0000-0000-000000000002';

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  testWidgets('Home, a post and its comments in Hindi', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      savedSettings: hindi,
      feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'नया प्रोजेक्ट #जयपुर', tags: ['जयपुर'], likeCount: 12, commentCount: 3)])
        ..trending['jaipur'] = ['जयपुर', 'plots'],
      notifications: FakeNotificationsRepository(notifications: [sampleNotification(1, 'post_commented', subjectId: 'p1')]),
    );

    expect(find.text('पोस्ट लिखें'), findsOneWidget);
    expect(find.text('जयपुर में ट्रेंडिंग'), findsOneWidget);
    expect(find.text('12 लाइक · 3 कमेंट'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'कमेंट'));
    await tester.pumpAndSettle();
    expect(find.text('कमेंट लिखें'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('सूचनाएँ'));
    await tester.pumpAndSettle();
    expect(find.text('Ravi Meena ने आपकी पोस्ट पर कमेंट किया'), findsOneWidget);
  });

  testWidgets('Chat list, a chat and a new group in Hindi', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      savedSettings: hindi,
      chats: FakeChatRepository(chats: [sampleChat(preview: 'नमस्ते')])
        ..infos['chat-with-$ravi'] = const ChatInfo(members: [me, ChatMember(id: ravi, name: 'Ravi Meena')])
        ..messages['chat-with-$ravi'] = [sampleMessage(id: 'm1', body: 'प्लॉट अभी उपलब्ध है?')],
      connections: FakeConnectionsRepository(connections: [samplePerson(ravi, 'Ravi Meena')]),
    );
    await openTab(tester, 'चैट');
    expect(find.text('नया ग्रुप'), findsOneWidget);

    await tester.tap(find.text('Ravi Meena'));
    await tester.pumpAndSettle();
    expect(find.text('मैसेज लिखें'), findsOneWidget);
    expect(find.text('आवाज़'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('नया ग्रुप'));
    await tester.pumpAndSettle();
    expect(find.text('ग्रुप बनाएँ'), findsWidgets);
  });

  testWidgets('Profile, my network, groups and privacy in Hindi', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      savedSettings: hindi,
      connections: FakeConnectionsRepository(requests: [samplePerson(ravi, 'Ravi Meena')], suggestions: [samplePerson('n1', 'Neha Jain')]),
      groups: FakeGroupsRepository()
        ..addGroup(const CommunityGroup(id: 'g1', name: 'जयपुर ब्रोकर', memberCount: 12), role: GroupRole.admin)
        ..threadsByGroup['g1'] = [sampleThread('t1', 'g1', 'प्लॉट के लिए सबसे अच्छा इलाका?', upvotes: 2, replies: 3)],
    );
    await openTab(tester, 'प्रोफ़ाइल');
    expect(find.text('मेरी प्रोफ़ाइल शेयर करें'), findsOneWidget);

    Future<void> openFromProfile(String text) async {
      await tester.scrollUntilVisible(find.text(text), 200,
          scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await openFromProfile('मेरा नेटवर्क');
    expect(find.text('जिन्हें आप जानते होंगे'), findsOneWidget);
    expect(find.text('मंज़ूर करें'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await openFromProfile('ग्रुप');
    await tester.tap(find.text('जयपुर ब्रोकर'));
    await tester.pumpAndSettle();
    expect(find.text('2 अपवोट'), findsOneWidget);
    expect(find.text('नई चर्चा'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await openFromProfile('प्राइवेसी की पसंद');
    await tester.scrollUntilVisible(find.text('मेरी प्रोफ़ाइल वेब पर दिखाएँ'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('मेरी प्रोफ़ाइल वेब पर दिखाएँ'), findsOneWidget);
  });
}
