import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import 'verification_repository.dart';

/// Same rule as the database: capital letters and digits, with slashes, spaces or dashes between.
final _reraNumberPattern = RegExp(r'^[A-Z0-9][A-Z0-9/ -]{3,38}[A-Z0-9]$');

/// Ask for the verified tick: RERA number plus a photo of the certificate. Opened from the Profile tab.
class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  final _reraController = TextEditingController();
  Uint8List? _certificate;
  bool _sending = false;
  String? _error;

  bool get _canSend => _reraNumberPattern.hasMatch(_reraController.text.trim()) && _certificate != null && !_sending;

  @override
  void dispose() {
    _reraController.dispose();
    super.dispose();
  }

  Future<void> _pickCertificate() async {
    final l10n = AppLocalizations.of(context);
    try {
      // Large enough that the certificate stays readable for the reviewer.
      final photo = await pickPhoto(context, maxDimension: 1600, quality: 85);
      if (photo != null) setState(() => _certificate = photo);
    } on UnsupportedPhotoException {
      setState(() => _error = l10n.photoNotSupported);
    }
  }

  Future<void> _send() async {
    final userId = ref.read(authServiceProvider).currentUserId;
    final certificate = _certificate;
    if (!_canSend || userId == null || certificate == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(verificationRepositoryProvider)
          .submit(userId: userId, reraNumber: _reraController.text.trim(), certificate: certificate);
      ref.invalidate(latestVerificationProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.verificationSent)));
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error, l10n));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final latestRequest = ref.watch(latestVerificationProvider);
    final latest = latestRequest.value;
    final certificate = _certificate;
    // Only once the latest request is known: one waiting for review, or approved, cannot be sent again.
    final canAsk = latestRequest.hasValue && (latest == null || latest.status == VerificationStatus.rejected);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.getVerified)),
      bottomNavigationBar: canAsk
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.x6, Spacing.x2, Spacing.x6, Spacing.x4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error case final error?) ...[
                      Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                      const SizedBox(height: Spacing.x2),
                    ],
                    FilledButton(
                      onPressed: _canSend ? _send : null,
                      child: _sending ? const ButtonSpinner() : Text(l10n.sendForReview),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.all(Spacing.x6),
        children: [
          Text(l10n.verifyIntro, style: theme.textTheme.bodyLarge),
          const SizedBox(height: Spacing.x6),
          if (!latestRequest.hasValue && latestRequest.hasError) ...[
            Text(friendlyErrorMessage(latestRequest.error!, l10n), style: theme.textTheme.bodyLarge),
            TextButton(onPressed: () => ref.invalidate(latestVerificationProvider), child: Text(l10n.tryAgain)),
          ] else if (!latestRequest.hasValue)
            const Skeleton(child: SkeletonBox(height: 56)),
          if (latest != null) ...[
            VerificationStatusText(request: latest),
            const SizedBox(height: Spacing.x6),
          ],
          if (canAsk) ...[
            TextField(
              controller: _reraController,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [_UpperCaseFormatter(), FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9/ -]')), LengthLimitingTextInputFormatter(40)],
              decoration: InputDecoration(labelText: l10n.reraNumberLabel, hintText: l10n.reraNumberHint),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: Spacing.x6),
            Text(l10n.certificatePhoto, style: theme.textTheme.titleMedium),
            const SizedBox(height: Spacing.x2),
            if (certificate != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.container),
                child: Image.memory(certificate, height: 200, fit: BoxFit.cover),
              ),
              const SizedBox(height: Spacing.x2),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _sending ? null : _pickCertificate,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(certificate == null ? l10n.addCertificatePhoto : l10n.changePhoto),
            ),
          ],
        ],
      ),
    );
  }
}

/// One line saying where the person's verification stands.
class VerificationStatusText extends StatelessWidget {
  const VerificationStatusText({super.key, required this.request});

  final VerificationRequest? request;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (request?.status) {
      null => (Icons.verified_outlined, colorScheme.onSurfaceVariant),
      VerificationStatus.pending => (Icons.hourglass_top, colorScheme.onSurfaceVariant),
      VerificationStatus.approved => (Icons.verified, colorScheme.onSurface),
      VerificationStatus.rejected => (Icons.error_outline, colorScheme.error),
    };
    final text = verificationStatusLine(request, l10n);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: Spacing.x3),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: color))),
      ],
    );
  }
}

/// Where the person's verification stands, in one plain sentence.
String verificationStatusLine(VerificationRequest? request, AppLocalizations l10n) => switch (request?.status) {
      null => l10n.verificationNone,
      VerificationStatus.pending => l10n.verificationPending,
      VerificationStatus.approved => l10n.verificationApproved,
      VerificationStatus.rejected => '${l10n.verificationRejected(request?.rejectionReason ?? '')} ${l10n.verificationTryAgain}',
    };

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}
