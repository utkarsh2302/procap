import 'package:procap/features/auth/device_repository.dart';

/// Stands in for device registration in widget tests.
class FakeDeviceRepository implements DeviceRepository {
  FakeDeviceRepository({this.boundToSomeoneElse = false});

  /// When true, this phone already belongs to another account.
  bool boundToSomeoneElse;

  int registerCalls = 0;

  @override
  Future<void> register() async {
    registerCalls++;
    if (boundToSomeoneElse) throw const DeviceInUseException();
  }
}
