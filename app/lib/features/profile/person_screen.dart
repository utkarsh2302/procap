import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'profile_providers.dart';
import 'profile_view.dart';

/// Someone else's profile: what they chose to show, nothing private, and no editing.
class PersonScreen extends ConsumerWidget {
  const PersonScreen({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(personProfileProvider(userId));
    return Scaffold(
      appBar: AppBar(),
      body: switch (profile) {
        AsyncData(value: final profile?) => ListView(
            padding: const EdgeInsets.all(Spacing.x6),
            children: [ProfileView(profile: profile)],
          ),
        AsyncData() => Center(child: Text(l10n.profileNotFound)),
        AsyncError(:final error) => Center(child: Text(friendlyErrorMessage(error, l10n))),
        _ => ListView(padding: const EdgeInsets.all(Spacing.x6), children: const [ProfileViewSkeleton()]),
      },
    );
  }
}
