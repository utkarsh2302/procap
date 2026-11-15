import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/event_logger.dart';
import 'package:procap/core/file_sharer.dart';
import 'package:procap/core/preferences.dart';
import 'package:procap/features/auth/auth_service.dart';
import 'package:procap/features/auth/device_repository.dart';
import 'package:procap/features/chat/chat_repository.dart';
import 'package:procap/features/chat/voice_recorder.dart';
import 'package:procap/features/consent/consent_kind.dart';
import 'package:procap/features/consent/consent_repository.dart';
import 'package:procap/features/feed/comments_repository.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/groups/groups_repository.dart';
import 'package:procap/features/companies/companies_repository.dart';
import 'package:procap/features/friends_map/friends_map_repository.dart';
import 'package:procap/features/friends_map/friends_map_screen.dart';
import 'package:procap/features/invites/invite_repository.dart';
import 'package:procap/features/portfolio/portfolio_repository.dart';
import 'package:procap/features/moderation/report_repository.dart';
import 'package:procap/features/network/connections_repository.dart';
import 'package:procap/features/notifications/notifications_repository.dart';
import 'package:procap/features/profile/profile_repository.dart';
import 'package:procap/features/verification/verification_repository.dart';
import 'package:procap/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'fake_auth_service.dart';
import 'fake_file_sharer.dart';
import 'fake_chat_repository.dart';
import 'fake_comments_repository.dart';
import 'fake_companies_repository.dart';
import 'fake_connections_repository.dart';
import 'fake_friends_map.dart';
import 'fake_portfolio_repository.dart';
import 'fake_consent_repository.dart';
import 'fake_device_repository.dart';
import 'fake_event_logger.dart';
import 'fake_feed_repository.dart';
import 'fake_groups_repository.dart';
import 'fake_invite_repository.dart';
import 'fake_notifications_repository.dart';
import 'fake_profile_repository.dart';
import 'fake_report_repository.dart';
import 'fake_voice_recorder.dart';
import 'fake_verification_repository.dart';

/// A low-cost Android phone's screen (360 × 780), so screens are tested at the size associates use.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Device settings of someone who has finished setup: language chosen.
const finishedSetupSettings = <String, Object>{'language': 'en'};

/// Starts the whole app the way main() does. By default the person has finished setup:
/// language chosen, signed in, core consent given, profile created.
/// Pass [savedSettings], [auth], [devices], [consents] or [profiles] to start at an earlier step,
/// [verifications] to preset a RERA verification request, [feeds] to preset the Home feed (empty by default),
/// [comments] to preset comments, [events] to see logged events, [reports] to see reports, [chats] to preset chats, [connections] to preset connections, [notifications] to preset notifications, [voiceRecorder] to play recording voice notes, [groups] to preset groups, [fileSharer] to see shared files, [invites] to see invites recorded, [companies] to preset companies, [portfolio] to preset portfolios, and [friendsMap] and [deviceArea] for the friends
/// map.
Future<({FakeAuthService auth, FakeConsentRepository consents, FakeProfileRepository profiles})> pumpProCapApp(
  WidgetTester tester, {
  Map<String, Object> savedSettings = finishedSetupSettings,
  FakeAuthService? auth,
  FakeDeviceRepository? devices,
  FakeConsentRepository? consents,
  FakeProfileRepository? profiles,
  FakeVerificationRepository? verifications,
  FakeFeedRepository? feeds,
  FakeCommentsRepository? comments,
  EventLogger? events,
  FakeReportRepository? reports,
  FakeChatRepository? chats,
  FakeConnectionsRepository? connections,
  FakeNotificationsRepository? notifications,
  FakeVoiceRecorder? voiceRecorder,
  FakeGroupsRepository? groups,
  FakeFileSharer? fileSharer,
  FakeInviteRepository? invites,
  FakeCompaniesRepository? companies,
  FakePortfolioRepository? portfolio,
  FakeFriendsMapRepository? friendsMap,
  FakeDeviceArea? deviceArea,
}) async {
  // Report post visibility every frame instead of on a timer the test would have to wait for.
  VisibilityDetectorController.instance.updateInterval = Duration.zero;
  SharedPreferences.setMockInitialValues(savedSettings);
  final preferences = await SharedPreferences.getInstance();
  final authService = auth ?? FakeAuthService(isSignedIn: true);
  final consentRepository = consents ?? FakeConsentRepository(current: {ConsentKind.core: true});
  final profileRepository = profiles ?? FakeProfileRepository(profileExists: true);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        authServiceProvider.overrideWithValue(authService),
        deviceRepositoryProvider.overrideWithValue(devices ?? FakeDeviceRepository()),
        consentRepositoryProvider.overrideWithValue(consentRepository),
        profileRepositoryProvider.overrideWithValue(profileRepository),
        verificationRepositoryProvider.overrideWithValue(verifications ?? FakeVerificationRepository()),
        feedRepositoryProvider.overrideWithValue(feeds ?? FakeFeedRepository()),
        commentsRepositoryProvider.overrideWithValue(comments ?? FakeCommentsRepository()),
        eventLoggerProvider.overrideWithValue(events ?? recordingEventLogger([])),
        reportRepositoryProvider.overrideWithValue(reports ?? FakeReportRepository()),
        chatRepositoryProvider.overrideWithValue(chats ?? FakeChatRepository()),
        connectionsRepositoryProvider.overrideWithValue(connections ?? FakeConnectionsRepository()),
        notificationsRepositoryProvider.overrideWithValue(notifications ?? FakeNotificationsRepository()),
        voiceRecorderProvider.overrideWithValue(voiceRecorder ?? FakeVoiceRecorder()),
        groupsRepositoryProvider.overrideWithValue(groups ?? FakeGroupsRepository()),
        fileSharerProvider.overrideWithValue(fileSharer ?? FakeFileSharer()),
        inviteRepositoryProvider.overrideWithValue(invites ?? FakeInviteRepository()),
        companiesRepositoryProvider.overrideWithValue(companies ?? FakeCompaniesRepository()),
        portfolioRepositoryProvider.overrideWithValue(portfolio ?? FakePortfolioRepository()),
        friendsMapRepositoryProvider.overrideWithValue(friendsMap ?? FakeFriendsMapRepository()),
        deviceAreaProvider.overrideWithValue(deviceArea ?? FakeDeviceArea()),
        // Native views cannot run in widget tests.
        mapViewProvider.overrideWithValue(({required initialCamera, required onMapCreated, required onStyleLoaded}) => const SizedBox.expand()),
      ],
      child: const ProCapApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (auth: authService, consents: consentRepository, profiles: profileRepository);
}
