import 'city.dart';

/// A person's public profile, as other signed-in people see it.
/// Private columns (preferred_language, confirmed_adult, deleted_at) are never read into it.
class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.city,
    this.companyName,
    this.photoPath,
    this.skills = const [],
    this.education,
    this.experienceYears,
    this.shareCode,
    this.showOnWeb = false,
  });

  /// The columns to select for a [Profile]; nothing private.
  static const columns = 'id, full_name, city, company_name, avatar_path, skills, education, experience_years, share_code, show_on_web';

  factory Profile.fromRow(Map<String, dynamic> row) => Profile(
        id: row['id'] as String,
        fullName: row['full_name'] as String,
        city: City.values.byName(row['city'] as String),
        companyName: row['company_name'] as String?,
        photoPath: row['avatar_path'] as String?,
        skills: (row['skills'] as List<dynamic>).cast<String>(),
        education: row['education'] as String?,
        experienceYears: row['experience_years'] as int?,
        shareCode: row['share_code'] as String?,
        showOnWeb: row['show_on_web'] as bool? ?? false,
      );

  final String id;
  final String fullName;
  final City city;
  final String? companyName;
  final String? photoPath;
  final List<String> skills;
  final String? education;
  final int? experienceYears;

  /// Carried by the person's share links: opens their public profile and says who invited a new person.
  final String? shareCode;

  /// Whether the person's public page on the web is on (off unless they turn it on).
  final bool showOnWeb;
}
