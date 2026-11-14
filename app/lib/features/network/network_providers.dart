import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/paged_list.dart';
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

/// "My connections", newest first.
final myConnectionsProvider =
    AsyncNotifierProvider.autoDispose<MyConnectionsController, PagedList<NetworkPerson>>(MyConnectionsController.new);

class MyConnectionsController extends PagedListController<NetworkPerson> {
  @override
  int get pageSize => connectionsPageSize;

  @override
  Future<List<NetworkPerson>> fetchPage(NetworkPerson? after) => ref.read(connectionsRepositoryProvider).connections(after: after);
}
