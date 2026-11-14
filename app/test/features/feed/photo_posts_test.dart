import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:procap/features/feed/post_photos.dart';

import '../../support/fake_feed_repository.dart';
import '../../support/fake_image_picker.dart';
import '../../support/pump_app.dart';

void main() {
  late FakeImagePicker picker;
  final realPicker = ImagePickerPlatform.instance;

  setUp(() => ImagePickerPlatform.instance = picker = FakeImagePicker(photo: samplePhoto));
  tearDown(() => ImagePickerPlatform.instance = realPicker);

  /// A low-cost Android phone's screen (360 × 780), so a post's photos fit the way they would for associates.
  void usePhoneScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<FakeFeedRepository> openNewPost(WidgetTester tester) async {
    final feeds = FakeFeedRepository();
    await pumpProCapApp(tester, feeds: feeds);
    await tester.tap(find.text('Write a post'));
    await tester.pumpAndSettle();
    return feeds;
  }

  Future<void> addPhotos(WidgetTester tester, {String from = 'Choose from gallery'}) async {
    await tester.tap(find.byIcon(Icons.add_photo_alternate_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(from));
    await tester.pumpAndSettle();
  }

  Finder removeButtons() => find.byTooltip('Remove photo');

  testWidgets('the feed shows at most four photos of a post, with +N for the rest', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', photoCount: 6)]));

    expect(find.bySemanticsLabel('Photo 1 of 6'), findsOneWidget);
    // The "+2" is read out with it: "Photo 4 of 6, +2".
    expect(find.bySemanticsLabel(RegExp(r'^Photo 4 of 6\s+\+2$')), findsOneWidget);
    expect(find.bySemanticsLabel('Photo 5 of 6'), findsNothing);
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('a post can be photos with no text', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', withText: false, photoCount: 1)]));

    expect(find.text('Ravi Meena'), findsOneWidget);
    expect(find.bySemanticsLabel('Photo 1 of 1'), findsOneWidget);
    expect(find.text('Post p1'), findsNothing);
  });

  testWidgets('tapping a photo opens it full screen, and swiping shows the next one', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', photoCount: 3)]));

    await tester.tap(find.bySemanticsLabel('Photo 2 of 3'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerScreen), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Photo 2 of 3')), findsOneWidget);
    expect(find.byType(NavigationBar).hitTestable(), findsNothing, reason: 'full screen, over the tabs');

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Photo 3 of 3')), findsOneWidget);
  });

  testWidgets('photos chosen from the gallery can be removed before posting', (tester) async {
    usePhoneScreen(tester);
    final feeds = await openNewPost(tester);
    picker.galleryCount = 3;

    await addPhotos(tester);
    expect(picker.lastMultiOptions?.limit, 10);
    expect(picker.lastMultiOptions?.imageOptions.maxWidth, 1600, reason: 'shrunk on the phone before upload');
    expect(removeButtons(), findsNWidgets(3));

    await tester.tap(removeButtons().first);
    await tester.pumpAndSettle();
    expect(removeButtons(), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'Site visit today');
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(feeds.createdPhotos.single, hasLength(2));
    expect(find.text('Site visit today'), findsOneWidget);
    expect(find.bySemanticsLabel('Photo 1 of 2'), findsOneWidget);
  });

  testWidgets('a post can be sent with photos and no text', (tester) async {
    usePhoneScreen(tester);
    final feeds = await openNewPost(tester);

    await addPhotos(tester, from: 'Take a photo');
    expect(picker.lastSource, ImageSource.camera);
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(feeds.posts.single.body, isNull);
    expect(feeds.createdPhotos.single, [samplePhoto]);
  });

  testWidgets('after 10 photos no more can be added', (tester) async {
    usePhoneScreen(tester);
    await openNewPost(tester);
    picker.galleryCount = 8;
    await addPhotos(tester);

    await addPhotos(tester);
    expect(picker.lastMultiOptions?.limit, 2, reason: 'the gallery offers only the photos still allowed');
    // 8 + 8 picked, but only 10 kept: extra photos are dropped if the phone ignores the limit.
    final addButton = find.ancestor(of: find.text('10 photos added (the most)'), matching: find.byType(OutlinedButton));
    expect(tester.widget<OutlinedButton>(addButton).onPressed, isNull);
  });

  testWidgets('a photo of an unsupported type is refused with a clear message', (tester) async {
    usePhoneScreen(tester);
    await openNewPost(tester);
    picker.photo = Uint8List.fromList([0x47, 0x49, 0x46, 0x38]); // GIF

    await addPhotos(tester);

    expect(find.text('This photo type is not supported. Please choose another photo.'), findsOneWidget);
    expect(removeButtons(), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('photo posts meet the guidelines in ${brightness.name} mode', (tester) async {
    usePhoneScreen(tester);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', photoCount: 5)]));

      Future<void> expectGuidelines() async {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await expectGuidelines();
      await tester.tap(find.bySemanticsLabel('Photo 1 of 5'));
      await tester.pumpAndSettle();
      await expectGuidelines();

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Write a post'));
      await tester.pumpAndSettle();
      picker.galleryCount = 2;
      await addPhotos(tester);
      await expectGuidelines();
    });
  }
}
