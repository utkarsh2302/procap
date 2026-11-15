import 'package:procap/features/portfolio/portfolio_repository.dart';

/// Portfolios in memory, for tests: items per person, newest first; additions go to [me].
class FakePortfolioRepository implements PortfolioRepository {
  FakePortfolioRepository({this.me = 'a0000000-0000-0000-0000-000000000001', Map<String, List<PortfolioItem>>? items})
      : itemsByPerson = items ?? {};

  final String me;
  final Map<String, List<PortfolioItem>> itemsByPerson;
  int _added = 0;

  @override
  Future<List<PortfolioItem>> items(String userId, {PortfolioItem? after}) async {
    final all = itemsByPerson[userId] ?? const [];
    final start = after == null ? 0 : all.indexWhere((item) => item.id == after.id) + 1;
    return all.skip(start).take(portfolioPageSize).toList();
  }

  @override
  Future<void> add({required PortfolioKind kind, required String title, String? detail, int? year}) async {
    _added++;
    (itemsByPerson[me] ??= []).insert(
      0,
      PortfolioItem(id: 'added-$_added', kind: kind, title: title, detail: detail, year: year, createdAt: DateTime.utc(2026, 11, 15)),
    );
  }

  @override
  Future<void> remove(String itemId) async {
    for (final list in itemsByPerson.values) {
      list.removeWhere((item) => item.id == itemId);
    }
  }
}
