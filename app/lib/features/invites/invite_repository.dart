import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:play_install_referrer/play_install_referrer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final inviteRepositoryProvider = Provider<InviteRepository>((ref) => InviteRepository(Supabase.instance.client));

/// Share codes as the database makes them: 8 letters and digits without look-alikes.
final _shareCodePattern = RegExp(r'^[a-hj-km-np-z2-9]{8}$');

/// The share code in a Play Store install referrer such as `ref=ab3cd4ef` (set by the web page's Get your own
/// button), or null if there is none or it is not a share code.
String? inviteCodeFromReferrer(String? referrer) {
  if (referrer == null || referrer.isEmpty) return null;
  final code = Uri.splitQueryString(referrer)['ref'];
  return code != null && _shareCodePattern.hasMatch(code) ? code : null;
}

/// Records who invited a new person (Task 6.4).
class InviteRepository {
  InviteRepository(this._client);

  final SupabaseClient _client;

  /// Records the inviter from the share code the Play Store install carried. Android only for now: iPhones get it from
  /// the link itself once Universal Links are set up (needs the Apple account). The server keeps only the first invite.
  Future<void> recordFromInstall() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final code = inviteCodeFromReferrer((await PlayInstallReferrer.installReferrer).installReferrer);
    if (code != null) await _client.rpc<bool>('record_invite', params: {'code': code});
  }
}
