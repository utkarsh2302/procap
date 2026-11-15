import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/profile/profile_screen.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:procap/features/verification/verification_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_image_picker.dart';
import '../../support/fake_verification_repository.dart';
import '../../support/pump_app.dart';

void main() {
  late FakeImagePicker picker;
  final realPicker = ImagePickerPlatform.instance;

  setUp(() => ImagePickerPlatform.instance = picker = FakeImagePicker(photo: samplePhoto));
  tearDown(() => ImagePickerPlatform.instance = realPicker);

  Future<FakeVerificationRepository> openVerification(WidgetTester tester, {VerificationRequest? latest}) async {
    final verifications = FakeVerificationRepository(latestRequest: latest);
    await pumpProCapApp(tester, verifications: verifications);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profile')));
    await tester.pumpAndSettle();
    // Below the profile and its portfolio.
    await tester.scrollUntilVisible(find.text('Get verified'), 200,
        scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.text('Get verified'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get verified'));
    await tester.pumpAndSettle();
    return verifications;
  }

  Future<void> addCertificatePhoto(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.text('Add certificate photo'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Add certificate photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
  }

  FilledButton sendButton(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('the Profile tab invites the person to get verified', (tester) async {
    await pumpProCapApp(tester);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profile')));
    await tester.pumpAndSettle();

    expect(find.text('Get verified'), findsOneWidget);
    expect(find.text('Add your RERA number to get the verified tick'), findsOneWidget);
  });

  testWidgets('sending the RERA number and a certificate photo files a request that waits for review', (tester) async {
    final verifications = await openVerification(tester);

    await tester.enterText(find.widgetWithText(TextField, 'RERA registration number'), 'raj/a/2019/1234');
    await addCertificatePhoto(tester);
    await tester.tap(find.text('Send for review'));
    await tester.pumpAndSettle();

    expect(verifications.submitted.single.reraNumber, 'RAJ/A/2019/1234', reason: 'typed in capitals, as RERA numbers are');
    expect(verifications.submitted.single.certificate, samplePhoto);
    expect(picker.lastSource, ImageSource.camera);
    expect(picker.lastOptions?.maxWidth, 1600, reason: 'large enough for the reviewer to read');
    expect(find.text('Sent for review'), findsOneWidget);
    expect(find.text('Waiting for review. We check within 2 working days.'), findsOneWidget);
  });

  testWidgets('Send stays disabled until both a valid RERA number and a photo are given', (tester) async {
    await openVerification(tester);

    expect(sendButton(tester).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'RERA registration number'), 'RAJ/A/2019/1234');
    await tester.pump();
    expect(sendButton(tester).onPressed, isNull, reason: 'no photo yet');
    await addCertificatePhoto(tester);
    expect(sendButton(tester).onPressed, isNotNull);
    await tester.enterText(find.widgetWithText(TextField, 'RERA registration number'), 'AB');
    await tester.pump();
    expect(sendButton(tester).onPressed, isNull, reason: 'too short to be a RERA number');
  });

  testWidgets('a photo of an unsupported type is refused with a clear message', (tester) async {
    await openVerification(tester);
    picker.photo = Uint8List.fromList([0x47, 0x49, 0x46, 0x38]); // GIF

    await addCertificatePhoto(tester);

    expect(find.text('This photo type is not supported. Please choose another photo.'), findsOneWidget);
  });

  testWidgets('while a request waits for review, it cannot be sent again', (tester) async {
    await openVerification(tester, latest: const VerificationRequest(status: VerificationStatus.pending));

    expect(find.text('Waiting for review. We check within 2 working days.'), findsWidgets);
    expect(find.text('Send for review'), findsNothing);
    expect(find.widgetWithText(TextField, 'RERA registration number'), findsNothing);
  });

  testWidgets('if the latest request cannot be loaded, no form is shown and the person can retry', (tester) async {
    final verifications = FakeVerificationRepository(latestRequest: const VerificationRequest(status: VerificationStatus.approved))
      ..latestError = AuthRetryableFetchException(message: 'offline');
    await pumpProCapApp(tester, verifications: verifications);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Get verified'), 200,
        scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.text('Get verified'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get verified'));
    await tester.pumpAndSettle();

    expect(find.text('No internet. Check your connection and try again.'), findsOneWidget);
    expect(find.text('Send for review'), findsNothing, reason: 'an approved person must not be offered the form');

    verifications.latestError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Verified'), findsWidgets);
    expect(find.text('Send for review'), findsNothing);
  });

  testWidgets('a rejected request shows the reason and lets the person send again', (tester) async {
    await openVerification(
      tester,
      latest: const VerificationRequest(status: VerificationStatus.rejected, rejectionReason: 'The certificate photo is blurred.'),
    );

    expect(find.text('Not approved: The certificate photo is blurred. Fix it and send again.'), findsWidgets);
    expect(find.text('Send for review'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the verification screen meets the guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openVerification(tester);
      await tester.enterText(find.widgetWithText(TextField, 'RERA registration number'), 'RAJ/A/2019/1234');
      await addCertificatePhoto(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
