import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/file_sharer.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../sharing/share_card.dart';
import '../sharing/share_card_screen.dart';
import '../verification/verification_repository.dart';
import '../verification/verification_screen.dart';
import '../portfolio/portfolio_section.dart';
import 'profile_providers.dart';
import 'profile_repository.dart';
import 'profile_view.dart';

/// The Profile tab: your profile as others see it, a way to edit it, and settings.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(myProfileProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabProfile)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myProfileProvider.future),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: Spacing.x6),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x6),
              child: switch (profile) {
                AsyncData(value: final profile?) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ProfileView(profile: profile),
                      const SizedBox(height: Spacing.x6),
                      // The sharing loop starts here: a card for WhatsApp Status with the person's invite link.
                      if (profile.shareCode case final shareCode?) ...[
                        FilledButton.icon(
                          onPressed: () => showShareCard(
                            context,
                            ShareCard.profile(name: profile.fullName, photoPath: profile.photoPath, shareCode: shareCode),
                          ),
                          icon: const Icon(Icons.share),
                          label: Text(l10n.shareMyProfile),
                        ),
                        const SizedBox(height: Spacing.x3),
                      ],
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        onPressed: () => context.push('/profile/edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(l10n.editProfile),
                      ),
                      const SizedBox(height: Spacing.x6),
                      PortfolioSection(userId: profile.id, isMine: true),
                    ],
                  ),
                AsyncError(:final error) => Column(
                    children: [
                      Text(friendlyErrorMessage(error, l10n), textAlign: TextAlign.center),
                      TextButton(onPressed: () => ref.invalidate(myProfileProvider), child: Text(l10n.tryAgain)),
                    ],
                  ),
                AsyncData() => Text(l10n.profileNotFound, textAlign: TextAlign.center),
                _ => const ProfileViewSkeleton(),
              },
            ),
            const SizedBox(height: Spacing.x4),
            ListTile(
              leading: Icon(
                ref.watch(latestVerificationProvider).value?.status == VerificationStatus.approved
                    ? Icons.verified
                    : Icons.verified_outlined,
              ),
              title: Text(l10n.getVerified),
              subtitle: Text(verificationStatusLine(ref.watch(latestVerificationProvider).value, l10n)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/verify'),
            ),
            ListTile(
              leading: const Icon(Icons.people_alt_outlined),
              title: Text(l10n.myNetwork),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/network'),
            ),
            ListTile(
              leading: const Icon(Icons.forum_outlined),
              title: Text(l10n.groups),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/groups'),
            ),
            const Divider(height: Spacing.x8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
              child: Text(l10n.settingsHeading, style: Theme.of(context).textTheme.titleMedium),
            ),
            ListTile(
              leading: const Icon(Icons.dark_mode_outlined),
              title: Text(l10n.appearance),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/appearance'),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: Text(l10n.notifications),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/notifications'),
            ),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(l10n.privacyChoices),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/privacy'),
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(l10n.downloadMyData),
              onTap: () => _downloadMyData(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l10n.signOut),
              onTap: () => ref.read(authServiceProvider).signOut(),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
              title: Text(l10n.deleteAccount, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => context.push('/profile/delete-account'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gets everything the person has given ProCap as a JSON file and opens the share sheet to save or send it.
Future<void> _downloadMyData(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final json = await ref.read(profileRepositoryProvider).exportMyData();
    await ref.read(fileSharerProvider).share(
          bytes: Uint8List.fromList(utf8.encode(json)),
          fileName: 'procap-my-data.json',
          mimeType: 'application/json',
          text: l10n.dataExportMessage,
        );
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
  }
}
