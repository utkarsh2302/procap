import 'dart:typed_data';

import 'package:procap/features/sharing/share_card_screen.dart';

/// Keeps what would go to the share sheet, for tests.
class FakeCardSharer implements CardSharer {
  final List<({Uint8List png, String text})> shared = [];

  @override
  Future<void> share(Uint8List png, String text) async => shared.add((png: png, text: text));
}
