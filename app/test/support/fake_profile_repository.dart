import 'dart:typed_data';

import 'package:procap/features/profile/profile_repository.dart';

/// Stands in for the Supabase profile table and photo storage in widget tests.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.profileExists = false});

  bool profileExists;

  /// When set, the next createProfile call fails with this error.
  Object? createError;

  /// While set, every hasProfile call fails with this error.
  Object? hasProfileError;

  /// How many times the app asked whether a profile exists.
  int hasProfileCalls = 0;

  NewProfile? createdProfile;
  Uint8List? uploadedPhoto;

  @override
  Future<bool> hasProfile(String userId) async {
    hasProfileCalls++;
    final error = hasProfileError;
    if (error != null) throw error;
    return profileExists;
  }

  @override
  Future<void> createProfile(String userId, NewProfile profile) async {
    final error = createError;
    if (error != null) {
      createError = null;
      throw error;
    }
    createdProfile = profile;
    profileExists = true;
  }

  @override
  Future<String> uploadPhoto(String userId, Uint8List bytes) async {
    uploadedPhoto = bytes;
    return '$userId/avatar';
  }
}
