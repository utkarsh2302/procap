import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/event_logger.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import 'share_card.dart';

/// Opens [card] full screen with one big Share button (WhatsApp, Instagram and the rest through the phone's share
/// sheet). The way every feature shares a card.
Future<void> showShareCard(BuildContext context, ShareCard card) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (context) => ShareCardScreen(card: card)));

final cardSharerProvider = Provider<CardSharer>((ref) => CardSharer());

/// Hands a card image and its link to the phone's share sheet.
class CardSharer {
  Future<void> share(Uint8List png, String text) async {
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/procap-card-${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(png);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], text: text));
  }
}

class ShareCardScreen extends ConsumerStatefulWidget {
  const ShareCardScreen({super.key, required this.card});

  final ShareCard card;

  @override
  ConsumerState<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends ConsumerState<ShareCardScreen> {
  final _cardKey = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sharing = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // 3× the 360 × 640 drawing: 1080 × 1920, the size of a WhatsApp Status or an Instagram Story.
      final image = await boundary.toImage(pixelRatio: 3);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      image.dispose();
      final card = widget.card;
      ref.read(eventLoggerProvider).log('share', subjectType: card.kind.name, subjectId: card.subjectId ?? card.shareCode);
      await ref.read(cardSharerProvider).share(png, '${l10n.shareCardMessage} ${card.url}');
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.shareButton)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Spacing.x6, Spacing.x2, Spacing.x6, Spacing.x4),
          child: FilledButton.icon(
            onPressed: _sharing ? null : _share,
            icon: _sharing ? const ButtonSpinner() : const Icon(Icons.share),
            label: Text(l10n.shareButton),
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.x4),
          // Shown smaller to fit the screen; saved at full size.
          child: FittedBox(
            child: RepaintBoundary(key: _cardKey, child: widget.card),
          ),
        ),
      ),
    );
  }
}
