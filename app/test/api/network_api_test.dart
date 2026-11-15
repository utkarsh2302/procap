// Connections and follows through the app's repository against the local Supabase.
@Tags(['api'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/network/connections_repository.dart';
import 'package:procap/features/profile/profile_repository.dart';

import 'package:procap/features/companies/companies_repository.dart';
import 'package:procap/features/profile/city.dart';

import 'test_people.dart';

void main() {
  test('a request is accepted and both people appear in each other\'s lists; suggestions leave them out', () async {
    final asha = await signUp('AshaNetwork');
    final ravi = await signUp('RaviNetwork');
    final ashaNetwork = ConnectionsRepository(asha.client);
    final raviNetwork = ConnectionsRepository(ravi.client);

    expect((await ashaNetwork.suggestions()).map((person) => person.id), contains(ravi.id));
    expect(await ashaNetwork.request(ravi.id), ConnectionStatus.requested);
    expect((await ashaNetwork.suggestions()).map((person) => person.id), isNot(contains(ravi.id)));

    expect((await raviNetwork.requests()).single.fullName, 'AshaNetwork');
    await raviNetwork.accept(asha.id);

    expect((await ashaNetwork.connections()).single.id, ravi.id);
    expect((await raviNetwork.connections()).single.id, asha.id);
    expect(await ashaNetwork.status(ravi.id), ConnectionStatus.connected);

    await ashaNetwork.follow(ravi.id);
    await ashaNetwork.follow(ravi.id);
    expect(await ashaNetwork.isFollowing(ravi.id, asha.id), isTrue);
    await ashaNetwork.unfollow(ravi.id);
    expect(await ashaNetwork.isFollowing(ravi.id, asha.id), isFalse);
  });

  test('a profile comes with its share code, for share cards and invite links', () async {
    final asha = await signUp('AshaShare');
    final profile = await ProfileRepository(asha.client).fetchProfile(asha.id);
    expect(profile?.shareCode, matches(RegExp(r'^[a-hj-km-np-z2-9]{8}$')));
  });

  test('a company in my city shows on its page with projects, and following it counts', () async {
    final asha = await signUp('AshaCompany');
    final company = (await admin.from('companies').insert({'name': 'API Homes', 'city': 'jaipur'}).select('id').single())['id'] as String;
    addTearDown(() => admin.from('companies').delete().eq('id', company));
    await admin.from('company_projects').insert({'company_id': company, 'name': 'API Enclave', 'locality': 'Tonk Road'});
    final repository = CompaniesRepository(asha.client);

    expect((await repository.cityCompanies(City.jaipur)).map((found) => found.id), contains(company));
    expect((await repository.projects(company)).single.name, 'API Enclave');
    expect(await repository.isFollowing(company), isFalse);

    await repository.follow(company);
    await repository.follow(company); // a double tap
    expect(await repository.isFollowing(company), isTrue);
    expect((await repository.company(company))?.followerCount, 1);

    await repository.unfollow(company, asha.id);
    expect(await repository.isFollowing(company), isFalse);
    expect((await repository.company(company))?.followerCount, 0);
  });
}
