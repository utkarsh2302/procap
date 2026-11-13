import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/photo_picker.dart';
import '../auth/auth_service.dart';

enum VerificationStatus { pending, approved, rejected }

/// The person's latest RERA verification request.
class VerificationRequest {
  const VerificationRequest({required this.status, this.rejectionReason});

  factory VerificationRequest.fromRow(Map<String, dynamic> row) => VerificationRequest(
        status: VerificationStatus.values.byName(row['status'] as String),
        rejectionReason: row['rejection_reason'] as String?,
      );

  final VerificationStatus status;
  final String? rejectionReason;
}

final verificationRepositoryProvider =
    Provider<VerificationRepository>((ref) => VerificationRepository(Supabase.instance.client));

/// The signed-in person's latest request, or null if they never asked.
final latestVerificationProvider = FutureProvider<VerificationRequest?>((ref) {
  ref.watch(authChangesProvider);
  return ref.watch(verificationRepositoryProvider).latest();
});

/// Sends RERA verification requests. The BrickBytes team reviews them in the admin panel.
class VerificationRepository {
  VerificationRepository(this._client);

  final SupabaseClient _client;

  Future<VerificationRequest?> latest() async {
    final row = await _client
        .from('verification_requests')
        .select('status, rejection_reason')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : VerificationRequest.fromRow(row);
  }

  /// Uploads the certificate photo into the person's own folder, then files the request.
  Future<void> submit({required String userId, required String reraNumber, required Uint8List certificate}) async {
    final contentType = photoContentType(certificate);
    if (contentType == null) throw const UnsupportedPhotoException();
    // A new file per request, so an earlier request keeps the photo it was judged on.
    final path = '$userId/certificate-${DateTime.now().toUtc().millisecondsSinceEpoch}';
    await _client.storage
        .from('rera-certificates')
        .uploadBinary(path, certificate, fileOptions: FileOptions(contentType: contentType));
    await _client.from('verification_requests').insert({'rera_number': reraNumber, 'certificate_path': path});
  }
}
