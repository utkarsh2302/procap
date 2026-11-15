import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../profile/city.dart';

final companiesRepositoryProvider = Provider<CompaniesRepository>((ref) => CompaniesRepository(Supabase.instance.client));

/// How many companies the Network screen shows for the reader's city; Explore cities (Task 5.5) will list them all.
const cityCompaniesShown = 10;

/// How many of a company's projects its page shows, newest first.
const companyProjectsShown = 50;

/// A developer company's page, as associates see it.
class Company {
  const Company({required this.id, required this.name, required this.city, this.logoUrl, this.about, this.followerCount = 0});

  final String id;
  final String name;
  final City city;
  final String? logoUrl;
  final String? about;
  final int followerCount;
}

/// One of a company's projects.
class CompanyProject {
  const CompanyProject({required this.id, required this.name, this.locality, this.description});

  final String id;
  final String name;
  final String? locality;
  final String? description;
}

/// Company pages and following them. Companies are created and edited on the web; the app only reads and follows.
class CompaniesRepository {
  CompaniesRepository(this._client);

  final SupabaseClient _client;

  Company _company(Map<String, dynamic> row) {
    final logoPath = row['logo_path'] as String?;
    return Company(
      id: row['id'] as String,
      name: row['name'] as String,
      city: City.values.asNameMap()[row['city']] ?? City.other,
      logoUrl: logoPath == null ? null : _client.storage.from('company-logos').getPublicUrl(logoPath),
      about: row['about'] as String?,
      followerCount: row['follower_count'] as int,
    );
  }

  static const _columns = 'id, name, city, logo_path, about, follower_count';

  /// Companies in [city], by name.
  Future<List<Company>> cityCompanies(City city) async {
    final rows = await _client.from('companies').select(_columns).eq('city', city.name).order('name').order('id').limit(cityCompaniesShown);
    return [for (final row in rows) _company(row)];
  }

  /// The company, or null if it no longer exists.
  Future<Company?> company(String companyId) async {
    final row = await _client.from('companies').select(_columns).eq('id', companyId).maybeSingle();
    return row == null ? null : _company(row);
  }

  Future<List<CompanyProject>> projects(String companyId) async {
    final rows = await _client
        .from('company_projects')
        .select('id, name, locality, description')
        .eq('company_id', companyId)
        .order('created_at', ascending: false)
        .order('id')
        .limit(companyProjectsShown);
    return [
      for (final row in rows)
        CompanyProject(
          id: row['id'] as String,
          name: row['name'] as String,
          locality: row['locality'] as String?,
          description: row['description'] as String?,
        ),
    ];
  }

  /// People read only their own follows, so this asks about the reader.
  Future<bool> isFollowing(String companyId) async =>
      (await _client.from('company_follows').select('company_id').eq('company_id', companyId).maybeSingle()) != null;

  Future<void> follow(String companyId) async {
    try {
      await _client.from('company_follows').insert({'company_id': companyId});
    } on PostgrestException catch (error) {
      // Already following (a double tap or a second phone): that is what was wanted.
      if (error.code != '23505') rethrow;
    }
  }

  /// [userId] is the reader: the delete is limited to their own follow by the database too.
  Future<void> unfollow(String companyId, String userId) =>
      _client.from('company_follows').delete().eq('company_id', companyId).eq('user_id', userId);
}
