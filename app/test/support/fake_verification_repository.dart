import 'dart:typed_data';

import 'package:procap/features/verification/verification_repository.dart';

/// Stands in for verification requests in widget tests.
class FakeVerificationRepository implements VerificationRepository {
  FakeVerificationRepository({this.latestRequest});

  VerificationRequest? latestRequest;

  /// Every submitted request, in order.
  final List<({String reraNumber, Uint8List certificate})> submitted = [];

  @override
  Future<VerificationRequest?> latest() async => latestRequest;

  @override
  Future<void> submit({required String userId, required String reraNumber, required Uint8List certificate}) async {
    submitted.add((reraNumber: reraNumber, certificate: certificate));
    latestRequest = const VerificationRequest(status: VerificationStatus.pending);
  }
}
