import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import 'companies_providers.dart';
import 'companies_repository.dart';

/// A developer company's page, like a Facebook page: logo, name, followers, Follow, about, then its projects.
class CompanyScreen extends ConsumerWidget {
  const CompanyScreen({super.key, required this.companyId});

  final String companyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final company = ref.watch(companyProvider(companyId));
    return Scaffold(
      appBar: AppBar(title: Text(company.value?.name ?? '')),
      body: switch (company) {
        AsyncValue(:final value?) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(companyProjectsProvider(companyId));
              await ref.refresh(companyProvider(companyId).future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              padding: const EdgeInsets.all(Spacing.x4),
              children: [
                CompanyLogo(company: value, radius: 48),
                const SizedBox(height: Spacing.x3),
                Text(value.name, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: Spacing.x1),
                Text(
                  '${value.city.label(l10n)} · ${l10n.companyFollowers(value.followerCount)}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Spacing.x4),
                Center(child: _FollowCompanyButton(companyId: companyId)),
                if (value.about case final about?) ...[
                  const SizedBox(height: Spacing.x4),
                  Text(about, style: theme.textTheme.bodyLarge),
                ],
                const SizedBox(height: Spacing.x6),
                Text(l10n.companyProjects, style: theme.textTheme.titleMedium),
                ...switch (ref.watch(companyProjectsProvider(companyId))) {
                  AsyncValue(:final value?) when value.isEmpty => [Text(l10n.companyNoProjects)],
                  AsyncValue(:final value?) => [
                      for (final project in value)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.apartment),
                          title: Text(project.name),
                          subtitle: project.locality == null ? null : Text(project.locality!),
                        ),
                    ],
                  AsyncValue(:final error?) => [Text(friendlyErrorMessage(error, l10n))],
                  _ => [const SkeletonList()],
                },
              ],
            ),
          ),
        AsyncValue(:final error?) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(companyProvider(companyId)),
              child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'),
            ),
          ),
        AsyncValue(hasValue: true) => Center(child: Text(l10n.companyNotFound)),
        _ => const SkeletonList(),
      },
    );
  }
}

/// The company's logo, or a building icon until it has one.
class CompanyLogo extends StatelessWidget {
  const CompanyLogo({super.key, required this.company, this.radius = 24});

  final Company company;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final logoUrl = company.logoUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colorScheme.surfaceContainerHighest,
      foregroundImage: logoUrl == null ? null : NetworkImage(logoUrl),
      child: Icon(Icons.business, size: radius, color: colorScheme.onSurfaceVariant),
    );
  }
}

/// Follow or Following, the page's one main action.
class _FollowCompanyButton extends ConsumerStatefulWidget {
  const _FollowCompanyButton({required this.companyId});

  final String companyId;

  @override
  ConsumerState<_FollowCompanyButton> createState() => _FollowCompanyButtonState();
}

class _FollowCompanyButtonState extends ConsumerState<_FollowCompanyButton> {
  bool _busy = false;

  Future<void> _toggle(bool following) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final userId = ref.read(authServiceProvider).currentUserId;
    if (userId == null) return;
    setState(() => _busy = true);
    try {
      final repository = ref.read(companiesRepositoryProvider);
      await (following ? repository.unfollow(widget.companyId, userId) : repository.follow(widget.companyId));
      if (!mounted) return;
      ref.invalidate(isFollowingCompanyProvider(widget.companyId));
      ref.invalidate(companyProvider(widget.companyId));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final following = ref.watch(isFollowingCompanyProvider(widget.companyId)).value;
    final icon = _busy ? const ButtonSpinner() : Icon(following == true ? Icons.check : Icons.add);
    final label = Text(following == true ? l10n.followingButton : l10n.followButton);
    final onPressed = following == null || _busy ? null : () => _toggle(following);
    return following == true
        ? OutlinedButton.icon(onPressed: onPressed, icon: icon, label: label)
        : FilledButton.icon(onPressed: onPressed, icon: icon, label: label);
  }
}
