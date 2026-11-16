import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/random_uuid.dart';

final deviceRepositoryProvider = Provider<DeviceRepository>((ref) => DeviceRepository(Supabase.instance.client));

/// Binds this phone to the signed-in account (one phone, one account).
class DeviceRepository {
  DeviceRepository(this._client);

  final SupabaseClient _client;

  static const _storage = FlutterSecureStorage();
  static const _deviceIdKey = 'device_id';

  /// Registers this phone for the signed-in person.
  /// Throws [DeviceInUseException] if the phone already belongs to another account.
  Future<void> register() async {
    // The web build is only a demo of the app: there is no phone to bind.
    if (kIsWeb) return;
    try {
      await _client.rpc<void>('register_device', params: {
        'device_id': await _deviceId(),
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      });
    } on PostgrestException catch (error) {
      if (error.message == 'device_in_use') throw const DeviceInUseException();
      rethrow;
    }
  }

  /// This install's id, created on first use and kept in secure storage.
  // shortcut: the id resets if the app is uninstalled on Android; add Play Integrity if fake accounts appear.
  Future<String> _deviceId() async {
    final saved = await _storage.read(key: _deviceIdKey);
    if (saved != null && isDeviceId(saved)) return saved;
    final created = randomUuid();
    await _storage.write(key: _deviceIdKey, value: created);
    return created;
  }
}

class DeviceInUseException implements Exception {
  const DeviceInUseException();
}

bool isDeviceId(String value) =>
    RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(value);
