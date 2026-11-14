import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'report_reason.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) => ReportRepository(Supabase.instance.client));

/// What can be reported; matches reports.subject_type in the database.
enum ReportSubject { post, comment, message }

/// Sends reports to the BrickBytes moderation queue.
class ReportRepository {
  ReportRepository(this._client);

  final SupabaseClient _client;

  /// Reports the post, comment or chat message. Reporting the same thing twice counts once and is not an error.
  Future<void> report(ReportSubject subject, String subjectId, ReportReason reason) async {
    try {
      await _client.from('reports').insert({'subject_type': subject.name, 'subject_id': subjectId, 'reason': reason.name});
    } on PostgrestException catch (error) {
      if (error.code != '23505') rethrow; // 23505: this person already reported it.
    }
  }
}
