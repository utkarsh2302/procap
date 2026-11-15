import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/paged_list.dart';

final portfolioRepositoryProvider = Provider<PortfolioRepository>((ref) => PortfolioRepository(Supabase.instance.client));

/// Portfolio items per page of a profile.
const portfolioPageSize = 20;

enum PortfolioKind { project, achievement }

/// A project the person worked on, or an achievement, on their profile.
class PortfolioItem {
  const PortfolioItem({required this.id, required this.kind, required this.title, this.detail, this.year, required this.createdAt});

  final String id;
  final PortfolioKind kind;
  final String title;
  final String? detail;
  final int? year;

  /// The profile's order (newest first) and its cursor.
  final DateTime createdAt;
}

class PortfolioRepository {
  PortfolioRepository(this._client);

  final SupabaseClient _client;

  /// [userId]'s items, newest first, [portfolioPageSize] at a time, after [after].
  Future<List<PortfolioItem>> items(String userId, {PortfolioItem? after}) async {
    var query = _client.from('portfolio_items').select('id, kind, title, detail, year, created_at').eq('user_id', userId);
    if (after != null) {
      final at = after.createdAt.toUtc().toIso8601String();
      query = query.lte('created_at', at).or('created_at.lt.$at,and(created_at.eq.$at,id.lt.${after.id})');
    }
    final rows = await query.order('created_at', ascending: false).order('id', ascending: false).limit(portfolioPageSize);
    return [
      for (final row in rows)
        PortfolioItem(
          id: row['id'] as String,
          kind: PortfolioKind.values.byName(row['kind'] as String),
          title: row['title'] as String,
          detail: row['detail'] as String?,
          year: row['year'] as int?,
          createdAt: DateTime.parse(row['created_at'] as String),
        ),
    ];
  }

  /// Adds to the signed-in person's portfolio (the database sets whose).
  Future<void> add({required PortfolioKind kind, required String title, String? detail, int? year}) =>
      _client.from('portfolio_items').insert({'kind': kind.name, 'title': title, 'detail': detail, 'year': year});

  Future<void> remove(String itemId) => _client.from('portfolio_items').delete().eq('id', itemId);
}

/// A person's portfolio, newest first.
final portfolioProvider =
    AsyncNotifierProvider.autoDispose.family<PortfolioController, PagedList<PortfolioItem>, String>(PortfolioController.new);

class PortfolioController extends PagedListController<PortfolioItem> {
  PortfolioController(this.userId);

  final String userId;

  @override
  int get pageSize => portfolioPageSize;

  @override
  Future<List<PortfolioItem>> fetchPage(PortfolioItem? after) => ref.read(portfolioRepositoryProvider).items(userId, after: after);
}
