import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_service.dart';
import 'connections_repository.dart';

final connectionStatusProvider = FutureProvider.autoDispose.family<ConnectionStatus, String>(
  (ref, personId) => ref.watch(connectionsRepositoryProvider).status(personId),
);

final isFollowingProvider = FutureProvider.autoDispose.family<bool, String>((ref, personId) async {
  final me = ref.watch(authServiceProvider).currentUserId;
  return me != null && await ref.watch(connectionsRepositoryProvider).isFollowing(personId, me);
});

final connectionRequestsProvider =
    FutureProvider.autoDispose<List<NetworkPerson>>((ref) => ref.watch(connectionsRepositoryProvider).requests());

final connectionSuggestionsProvider =
    FutureProvider.autoDispose<List<NetworkPerson>>((ref) => ref.watch(connectionsRepositoryProvider).suggestions());

/// My connections loaded so far, and whether more can be loaded.
class ConnectionsState {
  const ConnectionsState({required this.people, required this.hasMore, this.loadMoreError});

  final List<NetworkPerson> people;
  final bool hasMore;
  final Object? loadMoreError;
}

final myConnectionsProvider = AsyncNotifierProvider.autoDispose<MyConnectionsController, ConnectionsState>(MyConnectionsController.new);

/// "My connections", newest first, [connectionsPageSize] at a time.
class MyConnectionsController extends AsyncNotifier<ConnectionsState> {
  bool _loadingMore = false;

  @override
  Future<ConnectionsState> build() async {
    final people = await ref.watch(connectionsRepositoryProvider).connections();
    return ConnectionsState(people: people, hasMore: people.length == connectionsPageSize);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore || current.people.isEmpty) return;
    _loadingMore = true;
    try {
      final next = await ref.read(connectionsRepositoryProvider).connections(after: current.people.last);
      if (!ref.mounted) return;
      state = AsyncData(ConnectionsState(people: [...current.people, ...next], hasMore: next.length == connectionsPageSize));
    } catch (error) {
      if (ref.mounted) state = AsyncData(ConnectionsState(people: current.people, hasMore: true, loadMoreError: error));
    } finally {
      _loadingMore = false;
    }
  }
}
