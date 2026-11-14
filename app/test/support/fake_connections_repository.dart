import 'package:procap/features/network/connections_repository.dart';
import 'package:procap/features/profile/city.dart';

/// Connections in memory, for tests, following the server's rules (a declined request looks pending to its sender).
class FakeConnectionsRepository implements ConnectionsRepository {
  FakeConnectionsRepository({List<NetworkPerson>? requests, List<NetworkPerson>? suggestions, List<NetworkPerson>? connections})
      : requestList = requests ?? [],
        suggestionList = suggestions ?? [],
        connectionList = connections ?? [];

  final Map<String, ConnectionStatus> statuses = {};
  final List<NetworkPerson> requestList;
  final List<NetworkPerson> suggestionList;
  final List<NetworkPerson> connectionList;
  final Set<String> following = {};

  @override
  Future<ConnectionStatus> status(String personId) async => statuses[personId] ?? ConnectionStatus.none;

  @override
  Future<ConnectionStatus> request(String personId) async {
    final current = await status(personId);
    if (current == ConnectionStatus.requestReceived) {
      await accept(personId);
    } else if (current == ConnectionStatus.none) {
      statuses[personId] = ConnectionStatus.requested;
      suggestionList.removeWhere((person) => person.id == personId);
    }
    return status(personId);
  }

  @override
  Future<void> accept(String personId) async {
    statuses[personId] = ConnectionStatus.connected;
    final person = requestList.where((person) => person.id == personId).firstOrNull;
    requestList.removeWhere((person) => person.id == personId);
    if (person != null) connectionList.insert(0, person);
  }

  @override
  Future<void> remove(String personId) async {
    statuses.remove(personId);
    requestList.removeWhere((person) => person.id == personId);
    connectionList.removeWhere((person) => person.id == personId);
  }

  @override
  Future<List<NetworkPerson>> requests() async => [...requestList];

  @override
  Future<List<NetworkPerson>> suggestions() async => [...suggestionList];

  @override
  Future<List<NetworkPerson>> connections({NetworkPerson? after}) async {
    final start = after == null ? 0 : connectionList.indexOf(after) + 1;
    return connectionList.skip(start).take(connectionsPageSize).toList();
  }

  @override
  Future<bool> isFollowing(String personId, String myId) async => following.contains(personId);

  @override
  Future<void> follow(String personId) async => following.add(personId);

  @override
  Future<void> unfollow(String personId) async => following.remove(personId);
}

NetworkPerson samplePerson(String id, String name, {String? company}) =>
    NetworkPerson(id: id, fullName: name, city: City.jaipur, companyName: company, since: DateTime.utc(2026, 11, 14));
