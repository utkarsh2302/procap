import 'dart:typed_data';

import 'package:procap/features/verification/verification_repository.dart';

/// Stands in for verification requests in widget tests.
class FakeVerificationRepository implements VerificationRepository {
  FakeVerificationRepository({this.latestRequest});

  VerificationRequest? latestRequest;

  /// While set, loading the latest request fails with this error.
  Object? latestError;

  /// Every submitted request, in order.
  final List<({String reraNumber, Uint8List certificate})> submitted = [];

  @override
  Future<VerificationRequest?> latest() async {
    final error = latestError;
    if (error != null) throw error;
    return latestRequest;
  }

  @override
  Future<void> submit({required String userId, required String reraNumber, required Uint8List certificate}) async {
    submitted.add((reraNumber: reraNumber, certificate: certificate));
    latestRequest = const VerificationRequest(status: VerificationStatus.pending);
  }
}
