import 'package:procap/features/companies/companies_repository.dart';
import 'package:procap/features/profile/city.dart';

/// Company pages in memory, for tests; following updates the follower count like the database's trigger.
class FakeCompaniesRepository implements CompaniesRepository {
  FakeCompaniesRepository({
    List<Company>? companies,
    Map<String, List<CompanyProject>>? projects,
    Map<String, List<CompanyOffer>>? offers,
    List<ContactRequest>? contactRequests,
  }) : companyList = companies ?? [],
       projectLists = projects ?? {},
       offerLists = offers ?? {},
       contactRequestList = contactRequests ?? [];

  final List<Company> companyList;
  final Map<String, List<CompanyProject>> projectLists;
  final Map<String, List<CompanyOffer>> offerLists;
  final Set<String> following = {};
  final Set<String> viewedOffers = {};
  final Set<String> optedIn = {};
  final List<ContactRequest> contactRequestList;
  final List<String> accepted = [];
  final List<String> declined = [];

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
  Future<List<CompanyOffer>> runningOffers(String companyId) async {
    final offers = offerLists[companyId] ?? const [];
    viewedOffers.addAll(offers.map((offer) => offer.id));
    return [
      for (final offer in offers)
        CompanyOffer(
          id: offer.id,
          kind: offer.kind,
          title: offer.title,
          details: offer.details,
          startsOn: offer.startsOn,
          endsOn: offer.endsOn,
          optedIn: optedIn.contains(offer.id),
        ),
    ];
  }

  @override
  Future<void> optIn(String offerId) async => optedIn.add(offerId);

  @override
  Future<void> optOut(String offerId, String userId) async => optedIn.remove(offerId);

  @override
  Future<List<ContactRequest>> myContactRequests() async =>
      contactRequestList.where((request) => !accepted.contains(request.id) && !declined.contains(request.id)).toList();

  /// Each accepted request opens the chat `chat-<request id>`.
  @override
  Future<String> acceptContactRequest(String requestId) async {
    accepted.add(requestId);
    return 'chat-$requestId';
  }

  @override
  Future<void> declineContactRequest(String requestId) async => declined.add(requestId);

  @override
  Future<bool> isFollowing(String companyId) async => following.contains(companyId);

  @override
  Future<void> follow(String companyId) async => following.add(companyId);

  @override
  Future<void> unfollow(String companyId, String userId) async => following.remove(companyId);
}
