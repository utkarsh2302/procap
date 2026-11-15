import 'package:procap/features/companies/companies_repository.dart';
import 'package:procap/features/profile/city.dart';

/// Company pages in memory, for tests; following updates the follower count like the database's trigger.
class FakeCompaniesRepository implements CompaniesRepository {
  FakeCompaniesRepository({List<Company>? companies, Map<String, List<CompanyProject>>? projects})
      : companyList = companies ?? [],
        projectLists = projects ?? {};

  final List<Company> companyList;
  final Map<String, List<CompanyProject>> projectLists;
  final Set<String> following = {};

  @override
  Future<List<Company>> cityCompanies(City city) async =>
      (companyList.where((company) => company.city == city).toList()..sort((a, b) => a.name.compareTo(b.name)))
          .take(cityCompaniesShown)
          .toList();

  @override
  Future<Company?> company(String companyId) async {
    final found = companyList.where((company) => company.id == companyId).firstOrNull;
    if (found == null) return null;
    return Company(
      id: found.id,
      name: found.name,
      city: found.city,
      logoUrl: found.logoUrl,
      about: found.about,
      followerCount: found.followerCount + (following.contains(companyId) ? 1 : 0),
    );
  }

  @override
  Future<List<CompanyProject>> projects(String companyId) async => projectLists[companyId] ?? const [];

  @override
  Future<bool> isFollowing(String companyId) async => following.contains(companyId);

  @override
  Future<void> follow(String companyId) async => following.add(companyId);

  @override
  Future<void> unfollow(String companyId, String userId) async => following.remove(companyId);
}
