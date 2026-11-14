import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_service.dart';
import 'app_notification.dart';
import 'notifications_repository.dart';

/// The bell's badge. Refreshed when the Home feed is pulled down and when the list is opened.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(authChangesProvider);
  return ref.watch(notificationsRepositoryProvider).unreadCount();
});

final notificationSettingsProvider =
    FutureProvider.autoDispose<Map<String, bool>>((ref) => ref.watch(notificationsRepositoryProvider).settings());

/// The notifications loaded so far, and whether more can be loaded.
class NotificationsState {
  const NotificationsState({required this.notifications, required this.hasMore, this.loadMoreError});

  final List<AppNotification> notifications;
  final bool hasMore;
  final Object? loadMoreError;
}

final notificationsProvider =
    AsyncNotifierProvider.autoDispose<NotificationsController, NotificationsState>(NotificationsController.new);

/// The notifications list, newest first. Opening it marks everything read (the bell badge clears), like Facebook.
class NotificationsController extends AsyncNotifier<NotificationsState> {
  bool _loadingMore = false;

  @override
  Future<NotificationsState> build() async {
    final repository = ref.watch(notificationsRepositoryProvider);
    final notifications = await repository.fetchPage();
    // Shown as unread this time (highlighted); read from now on. Best effort.
    repository.markAllRead().then((_) {
      if (ref.mounted) ref.invalidate(unreadNotificationsProvider);
    }, onError: (Object _) {});
    return NotificationsState(notifications: notifications, hasMore: notifications.length == notificationsPageSize);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore || current.notifications.isEmpty) return;
    _loadingMore = true;
    try {
      final next = await ref.read(notificationsRepositoryProvider).fetchPage(after: current.notifications.last);
      if (!ref.mounted) return;
      state = AsyncData(NotificationsState(
        notifications: [...current.notifications, ...next],
        hasMore: next.length == notificationsPageSize,
      ));
    } catch (error) {
      if (ref.mounted) state = AsyncData(NotificationsState(notifications: current.notifications, hasMore: true, loadMoreError: error));
    } finally {
      _loadingMore = false;
    }
  }
}
