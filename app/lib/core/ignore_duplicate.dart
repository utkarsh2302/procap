import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs [insert], treating "already there" (Postgres unique violation 23505) as done: a double tap, a retry after a
/// dropped connection, or a second phone wanted exactly that row.
Future<void> ignoreDuplicate(Future<Object?> insert) async {
  try {
    await insert;
  } on PostgrestException catch (error) {
    if (error.code != '23505') rethrow;
  }
}
