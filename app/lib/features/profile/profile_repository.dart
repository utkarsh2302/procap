import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'city.dart';
import 'profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) => ProfileRepository(Supabase.instance.client));

/// What a person fills in during onboarding.
class NewProfile {
  const NewProfile({
    required this.fullName,
    required this.city,
    required this.preferredLanguage,
    required this.confirmedAdult,
    this.companyName,
    this.photoPath,
  });

  final String fullName;
  final City city;
  final String preferredLanguage;
  final bool confirmedAdult;
  final String? companyName;
  final String? photoPath;
}

/// Reads and writes the signed-in person's profile. Access rules live in the database (row-level security).
class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<bool> hasProfile(String userId) async =>
      await _client.from('profiles').select('id').eq('id', userId).maybeSingle() != null;

  /// The profile with [userId], or null if it does not exist or was deleted.
  Future<Profile?> fetchProfile(String userId) async {
    final row = await _client.from('profiles').select(Profile.columns).eq('id', userId).maybeSingle();
    return row == null ? null : Profile.fromRow(row);
  }

  /// Saves the editable fields of the person's own profile.
  Future<void> updateProfile(Profile profile) => _client.from('profiles').update({
        'full_name': profile.fullName,
        'city': profile.city.name,
        'company_name': profile.companyName,
        'avatar_path': profile.photoPath,
        'skills': profile.skills,
        'education': profile.education,
        'experience_years': profile.experienceYears,
      }).eq('id', profile.id);

  /// A short-lived link to a profile photo (the bucket is private).
  Future<String> photoUrl(String photoPath) =>
      _client.storage.from('avatars').createSignedUrl(photoPath, const Duration(hours: 1).inSeconds);

  /// Creates the profile. Returns normally if it already exists (for example, a retry after a dropped connection).
  Future<void> createProfile(String userId, NewProfile profile) async {
    try {
      await _client.from('profiles').insert({
        'id': userId,
        'full_name': profile.fullName,
        'city': profile.city.name,
        'company_name': profile.companyName,
        'avatar_path': profile.photoPath,
        'preferred_language': profile.preferredLanguage,
        'confirmed_adult': profile.confirmedAdult,
      });
    } on PostgrestException catch (error) {
      if (error.code != '23505') rethrow; // 23505: unique violation, so the profile is already there.
    }
  }

  /// Uploads a profile photo into the person's own folder and returns its storage path.
  /// Throws [UnsupportedPhotoException] for anything but JPEG, PNG or WebP.
  Future<String> uploadPhoto(String userId, Uint8List bytes) async {
    final contentType = photoContentType(bytes);
    if (contentType == null) throw const UnsupportedPhotoException();
    final path = '$userId/avatar';
    await _client.storage
        .from('avatars')
        .uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType, upsert: true));
    return path;
  }
}

class UnsupportedPhotoException implements Exception {
  const UnsupportedPhotoException();
}

/// The image type from the file's first bytes, or null if it is not JPEG, PNG or WebP.
String? photoContentType(Uint8List bytes) {
  bool startsWith(List<int> prefix, [int offset = 0]) =>
      bytes.length >= offset + prefix.length &&
      Iterable<int>.generate(prefix.length).every((i) => bytes[offset + i] == prefix[i]);

  if (startsWith([0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (startsWith([0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (startsWith([0x52, 0x49, 0x46, 0x46]) && startsWith([0x57, 0x45, 0x42, 0x50], 8)) return 'image/webp';
  return null;
}
