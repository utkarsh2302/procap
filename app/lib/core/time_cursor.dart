import 'package:supabase_flutter/supabase_flutter.dart';

extension TimeCursor on PostgrestFilterBuilder<PostgrestList> {
  /// One page of [limit] rows in (time, id) order, newest first unless [oldestFirst], starting after the row at
  /// ([afterTime], [afterId]). The cursor and the order are set together here because they must agree: supabase-dart
  /// sorts newest first unless told otherwise, and a mismatched `lt`/`gt` silently skips or repeats rows. Rows made at
  /// the same instant are neither skipped nor repeated. The extra `lte`/`gte` changes no result; it lets Postgres start
  /// the index scan at the cursor, which an `or` alone does not.
  PostgrestTransformBuilder<PostgrestList> pageByTime({
    required DateTime? afterTime,
    required Object? afterId,
    required int limit,
    bool oldestFirst = false,
    String timeColumn = 'created_at',
    String idColumn = 'id',
  }) {
    var query = this;
    if (afterTime != null && afterId != null) {
      final at = afterTime.toUtc().toIso8601String();
      final past = oldestFirst ? 'gt' : 'lt';
      query = (oldestFirst ? query.gte(timeColumn, at) : query.lte(timeColumn, at))
          .or('$timeColumn.$past.$at,and($timeColumn.eq.$at,$idColumn.$past.$afterId)');
    }
    return query.order(timeColumn, ascending: oldestFirst).order(idColumn, ascending: oldestFirst).limit(limit);
  }
}
