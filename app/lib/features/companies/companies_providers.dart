import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'companies_repository.dart';

/// Companies in the reader's city, for the Network screen.
final cityCompaniesProvider = FutureProvider.autoDispose<List<Company>>((ref) async {
  final profile = await ref.watch(myProfileProvider.future);
  if (profile == null) return const [];
  return ref.watch(companiesRepositoryProvider).cityCompanies(profile.city);
});

final companyProvider =
    FutureProvider.autoDispose.family<Company?, String>((ref, companyId) => ref.watch(companiesRepositoryProvider).company(companyId));

final companyProjectsProvider = FutureProvider.autoDispose.family<List<CompanyProject>, String>(
    (ref, companyId) => ref.watch(companiesRepositoryProvider).projects(companyId));

final companyOffersProvider = FutureProvider.autoDispose.family<List<CompanyOffer>, String>(
    (ref, companyId) => ref.watch(companiesRepositoryProvider).runningOffers(companyId));

final contactRequestsProvider =
    FutureProvider.autoDispose<List<ContactRequest>>((ref) => ref.watch(companiesRepositoryProvider).myContactRequests());

final isFollowingCompanyProvider = FutureProvider.autoDispose.family<bool, String>(
    (ref, companyId) => ref.watch(companiesRepositoryProvider).isFollowing(companyId));
