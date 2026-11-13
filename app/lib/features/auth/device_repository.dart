import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    try {
      await _client.rpc<void>('register_device', params: {
        'device_id': await _deviceId(),
        'platform': Platform.isIOS ? 'ios' : 'android',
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
    final created = newDeviceId();
    await _storage.write(key: _deviceIdKey, value: created);
    return created;
  }
}

class DeviceInUseException implements Exception {
  const DeviceInUseException();
}

/// A random version-4 UUID, the format the devices table accepts.
String newDeviceId([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

bool isDeviceId(String value) =>
    RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(value);
