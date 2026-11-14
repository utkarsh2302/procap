import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/code_point_limit_formatter.dart';
import '../../core/friendly_error_message.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import 'city.dart';
import 'city_field.dart';
import 'profile.dart';
import 'profile_photo.dart';
import 'profile_providers.dart';
import 'profile_repository.dart';

/// Edits the signed-in person's own profile. Opened from the Profile tab once the profile has loaded.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _maxSkills = 10;

  late final _nameController = TextEditingController(text: widget.profile.fullName);
  late final _companyController = TextEditingController(text: widget.profile.companyName);
  late final _educationController = TextEditingController(text: widget.profile.education);
  late final _experienceController = TextEditingController(text: widget.profile.experienceYears?.toString());
  final _skillController = TextEditingController();
  late City _city = widget.profile.city;
  late final List<String> _skills = [...widget.profile.skills];
  Uint8List? _newPhoto;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_nameController, _companyController, _educationController, _experienceController, _skillController]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addSkill() {
    final skill = _skillController.text.trim();
    if (skill.isEmpty || _skills.length >= _maxSkills || _skills.contains(skill)) return;
    setState(() => _skills.add(skill));
    _skillController.clear();
  }

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    try {
      final photo = await pickPhoto(context, maxDimension: 512);
      if (photo != null) setState(() => _newPhoto = photo);
    } on UnsupportedPhotoException {
      setState(() => _error = l10n.photoNotSupported);
    }
  }

  String? _trimmedOrNull(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _saving) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = ref.read(profileRepositoryProvider);
      final newPhoto = _newPhoto;
      final photoPath = newPhoto == null ? widget.profile.photoPath : await repository.uploadPhoto(widget.profile.id, newPhoto);
      await repository.updateProfile(
        Profile(
          id: widget.profile.id,
          fullName: name,
          city: _city,
          companyName: _trimmedOrNull(_companyController),
          photoPath: photoPath,
          skills: _skills,
          education: _trimmedOrNull(_educationController),
          experienceYears: int.tryParse(_experienceController.text),
        ),
      );
      // The photo keeps its storage path when replaced, so drop the old link to show the new photo.
      if (photoPath != null) ref.invalidate(photoUrlProvider(photoPath));
      ref.invalidate(myProfileProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.profileSaved)));
      if (mounted) context.pop();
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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.editProfile)),
      bottomNavigationBar: SafeArea(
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
                onPressed: _nameController.text.trim().isEmpty || _saving ? null : _save,
                child: _saving ? const ButtonSpinner() : Text(l10n.save),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.x6),
        children: [
          Center(
            child: Column(
              children: [
                ProfileAvatar(photoPath: widget.profile.photoPath, localPhoto: _newPhoto),
                TextButton.icon(
                  onPressed: _saving ? null : _pickPhoto,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(l10n.changePhoto),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.x4),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [CodePointLimitFormatter(80)],
            decoration: InputDecoration(labelText: l10n.fullNameLabel),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Spacing.x4),
          CityField(city: _city, onChanged: (city) => setState(() => _city = city ?? _city)),
          const SizedBox(height: Spacing.x4),
          TextField(
            controller: _companyController,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [CodePointLimitFormatter(120)],
            decoration: InputDecoration(labelText: l10n.companyLabel),
          ),
          const SizedBox(height: Spacing.x4),
          TextField(
            controller: _experienceController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, _MaxValueFormatter(60)],
            decoration: InputDecoration(labelText: l10n.experienceLabel),
          ),
          const SizedBox(height: Spacing.x4),
          TextField(
            controller: _educationController,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [CodePointLimitFormatter(200)],
            decoration: InputDecoration(labelText: l10n.educationLabel),
          ),
          const SizedBox(height: Spacing.x6),
          Text(l10n.skillsLabel, style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.x2),
          Wrap(
            spacing: Spacing.x2,
            runSpacing: Spacing.x2,
            children: [
              for (final skill in _skills)
                InputChip(
                  label: Text(skill),
                  deleteButtonTooltipMessage: l10n.removeSkill(skill),
                  onDeleted: () => setState(() => _skills.remove(skill)),
                ),
            ],
          ),
          const SizedBox(height: Spacing.x2),
          if (_skills.length < _maxSkills)
            TextField(
              controller: _skillController,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [CodePointLimitFormatter(40)],
              decoration: InputDecoration(
                labelText: l10n.addSkillLabel,
                suffixIcon: TextButton(onPressed: _addSkill, child: Text(l10n.addSkill)),
              ),
              onSubmitted: (_) => _addSkill(),
            )
          else
            Text(l10n.skillsLimit, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Keeps a number field at or below [max] (experience is 0 to 60 years).
class _MaxValueFormatter extends TextInputFormatter {
  const _MaxValueFormatter(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final value = int.tryParse(newValue.text);
    return value == null || value <= max ? newValue : oldValue;
  }
}
