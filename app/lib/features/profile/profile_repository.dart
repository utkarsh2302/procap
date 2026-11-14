import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/photo_picker.dart';
import 'city.dart';
import 'profile.dart';

/// How long a profile photo link works before a new one is needed.
const photoLinkLifetime = Duration(hours: 1);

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

  /// Turns the person's public web page (`procap.brickbytes.in/u/<share code>`) on or off.
  Future<void> setShownOnWeb(String userId, bool shown) =>
      _client.from('profiles').update({'show_on_web': shown}).eq('id', userId);

  /// A short-lived link to a profile photo (the bucket is private). Valid for [photoLinkLifetime].
  Future<String> photoUrl(String photoPath) =>
      _client.storage.from('avatars').createSignedUrl(photoPath, photoLinkLifetime.inSeconds);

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
