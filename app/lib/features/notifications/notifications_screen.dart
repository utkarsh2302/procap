import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../feed/post_card.dart';
import '../profile/profile_photo.dart';
import 'app_notification.dart';
import 'notifications_providers.dart';
import 'notifications_repository.dart';

/// The bell on Home: opens the notifications, with a count of unread ones, like Facebook's.
class NotificationsBell extends ConsumerWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    return IconButton(
      tooltip: AppLocalizations.of(context).notifications,
      onPressed: () => context.push('/home/notifications'),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread >= maxUnreadCounted ? '99+' : '$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

/// Notifications, newest first; new ones highlighted; tap one to open what it is about.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notifications)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future).then((_) {}, onError: (_) {}),
        child: switch (ref.watch(notificationsProvider)) {
          AsyncValue(:final value?) when value.notifications.isEmpty => ListView(
              padding: const EdgeInsets.all(Spacing.x6),
              children: [Text(l10n.notificationsEmpty, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center)],
            ),
          AsyncValue(:final value?) => ListView.builder(
              itemCount: value.notifications.length + 1,
              itemBuilder: (context, index) {
                if (index < value.notifications.length) return _NotificationRow(notification: value.notifications[index]);
                if (value.loadMoreError case final error?) {
                  return TextButton(
                    onPressed: ref.read(notificationsProvider.notifier).loadMore,
                    child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'),
                  );
                }
                if (value.hasMore) WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(notificationsProvider.notifier).loadMore());
                return const SizedBox(height: Spacing.x8);
              },
            ),
          AsyncValue(:final error?) => ListView(
              padding: const EdgeInsets.all(Spacing.x6),
              children: [
                Text(friendlyErrorMessage(error, l10n), style: theme.textTheme.bodyLarge),
                TextButton(onPressed: () => ref.invalidate(notificationsProvider), child: Text(l10n.tryAgain)),
              ],
            ),
          _ => const SkeletonList(),
        },
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final route = notification.route;
    return ListTile(
      tileColor: notification.readAt == null ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35) : null,
      minVerticalPadding: Spacing.x3,
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          ProfileAvatar(photoPath: notification.actorPhotoPath, radius: 24),
          Positioned(
            right: -4,
            bottom: -4,
            child: CircleAvatar(
              radius: 11,
              backgroundColor: theme.colorScheme.primary,
              child: Icon(notification.kind?.icon ?? Icons.notifications_outlined, size: 13, color: theme.colorScheme.onPrimary),
            ),
          ),
        ],
      ),
      title: Text(notification.text(l10n)),
      subtitle: Text(postTimeLabel(notification.createdAt, DateTime.now(), l10n, Localizations.localeOf(context).toLanguageTag())),
      onTap: route == null ? null : () => context.push(route),
    );
  }
}
