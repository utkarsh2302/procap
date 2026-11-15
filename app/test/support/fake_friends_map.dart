import 'package:procap/features/friends_map/friends_map_repository.dart';

/// The friends map's server side in memory, for tests.
class FakeFriendsMapRepository implements FriendsMapRepository {
  FakeFriendsMapRepository({List<MapFriend>? friends}) : friends = friends ?? [];

  final List<MapFriend> friends;
  final Set<String> hidden = {};
  ({double lat, double lng})? myArea;

  @override
  Future<void> setMyArea(double lat, double lng) async => myArea = (lat: lat, lng: lng);

  @override
  Future<List<MapFriend>> friendsOnMap() async => friends;

  @override
  Future<Set<String>> hiddenFrom() async => {...hidden};

  @override
  Future<void> hideFrom(String personId, {required bool hide}) async => hide ? hidden.add(personId) : hidden.remove(personId);
}

/// A phone location for tests: no permission until [askPermission] grants it (when [grants] is true).
class FakeDeviceArea implements DeviceArea {
  FakeDeviceArea({this.permitted = false, this.grants = true});

  bool permitted;
  final bool grants;
  int asked = 0;

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<bool> askPermission() async {
    asked++;
    return permitted = grants;
  }

  @override
  Future<({double lat, double lng})?> read() async => permitted ? (lat: 26.912434, lng: 75.78727) : null;
}
