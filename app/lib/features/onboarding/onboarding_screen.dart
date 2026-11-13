import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/language.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../profile/city.dart';
import '../profile/profile_repository.dart';
import '../profile/profile_status.dart';

/// After first sign-in: name, photo (optional), city, company (optional) and the 18+ confirmation.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  City? _city;
  bool _confirmedAdult = false;
  Uint8List? _photo;
  bool _saving = false;
  String? _error;

  bool get _canContinue => _nameController.text.trim().isNotEmpty && _city != null && _confirmedAdult && !_saving;

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.takePhoto),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.choosePhoto),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    // 512 px is plenty for a profile photo and keeps uploads small on slow networks.
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 512, maxHeight: 512, imageQuality: 80);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (photoContentType(bytes) == null) {
      setState(() => _error = l10n.photoNotSupported);
      return;
    }
    setState(() {
      _photo = bytes;
      _error = null;
    });
  }

  Future<void> _save() async {
    final userId = ref.read(authServiceProvider).currentUserId;
    final city = _city;
    if (!_canContinue || userId == null || city == null) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = ref.read(profileRepositoryProvider);
      final photo = _photo;
      final photoPath = photo == null ? null : await repository.uploadPhoto(userId, photo);
      final company = _companyController.text.trim();
      await repository.createProfile(
        userId,
        NewProfile(
          fullName: _nameController.text.trim(),
          city: city,
          companyName: company.isEmpty ? null : company,
          photoPath: photoPath,
          preferredLanguage: (ref.read(languageProvider) ?? AppLanguage.english).code,
          confirmedAdult: _confirmedAdult,
        ),
      );
      await ref.read(profileStatusProvider.notifier).markComplete();
    } on UnsupportedPhotoException {
      if (mounted) setState(() => _error = l10n.photoNotSupported);
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error, l10n));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final photo = _photo;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Spacing.x6),
          children: [
            Text(l10n.onboardingTitle, style: theme.textTheme.headlineSmall),
            const SizedBox(height: Spacing.x2),
            Text(l10n.onboardingSubtitle, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: Spacing.x6),
            Center(
              child: Column(
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(shape: CircleBorder(side: BorderSide(color: theme.colorScheme.outline))),
                    child: CircleAvatar(
                      radius: 48,
                      backgroundColor: theme.colorScheme.surface,
                      foregroundImage: photo == null ? null : MemoryImage(photo),
                      child: Icon(Icons.person, size: 48, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _saving ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(photo == null ? l10n.addPhoto : l10n.changePhoto),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.x4),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              inputFormatters: [LengthLimitingTextInputFormatter(80)],
              decoration: InputDecoration(labelText: l10n.fullNameLabel),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Spacing.x4),
            DropdownButtonFormField<City>(
              initialValue: _city,
              decoration: InputDecoration(labelText: l10n.cityLabel),
              items: [for (final city in City.values) DropdownMenuItem(value: city, child: Text(city.label(l10n)))],
              onChanged: (city) => setState(() => _city = city),
            ),
            const SizedBox(height: Spacing.x4),
            TextField(
              controller: _companyController,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(120)],
              decoration: InputDecoration(labelText: l10n.companyLabel),
            ),
            const SizedBox(height: Spacing.x2),
            CheckboxListTile(
              value: _confirmedAdult,
              onChanged: (checked) => setState(() => _confirmedAdult = checked ?? false),
              title: Text(l10n.confirmAdult),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            if (_error case final error?) ...[
              const SizedBox(height: Spacing.x2),
              Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: Spacing.x6),
            FilledButton(
              onPressed: _canContinue ? _save : null,
              child: _saving ? const ButtonSpinner() : Text(l10n.continueButton),
            ),
          ],
        ),
      ),
    );
  }
}
