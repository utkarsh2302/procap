import 'package:procap/features/moderation/report_reason.dart';
import 'package:procap/features/moderation/report_repository.dart';

/// Keeps reports in memory, for tests. Set [reportError] to make sending fail.
class FakeReportRepository implements ReportRepository {
  final List<(ReportSubject, String, ReportReason)> reports = [];
  Object? reportError;

  @override
  Future<void> report(ReportSubject subject, String subjectId, ReportReason reason) async {
    if (reportError case final error?) throw error;
    reports.add((subject, subjectId, reason));
  }
}
