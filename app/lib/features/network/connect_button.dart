import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import 'connections_repository.dart';
import 'network_providers.dart';

/// Refreshes everything that shows connections after one changes.
void refreshNetwork(WidgetRef ref, String personId) {
  ref.invalidate(connectionStatusProvider(personId));
  ref.invalidate(connectionRequestsProvider);
  ref.invalidate(connectionSuggestionsProvider);
  ref.invalidate(myConnectionsProvider);
}

/// Connect, Requested (tap to cancel, with Undo), Accept, or Connected (tap to remove), like Facebook's
/// Add friend button.
class ConnectButton extends ConsumerStatefulWidget {
  const ConnectButton({super.key, required this.personId});

  final String personId;

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(ConnectionsRepository repository) change, {SnackBar? done}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await change(ref.read(connectionsRepositoryProvider));
      if (!mounted) return;
      refreshNetwork(ref, widget.personId);
      if (done != null) messenger.showSnackBar(done);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRemove() async {
    final l10n = AppLocalizations.of(context);
    final remove = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.person_remove_outlined),
          title: Text(l10n.removeConnection),
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (remove == true) await _run((repository) => repository.remove(widget.personId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final statusValue = ref.watch(connectionStatusProvider(widget.personId));
    final status = statusValue.value;
    if (status == null) {
      // Could not load (offline): offer to try again rather than spinning for ever.
      if (statusValue.hasError) {
        return OutlinedButton.icon(
          onPressed: () => ref.invalidate(connectionStatusProvider(widget.personId)),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.tryAgain),
        );
      }
      return const OutlinedButton(onPressed: null, child: ButtonSpinner());
    }
    final icon = _busy ? const ButtonSpinner() : null;
    return switch (status) {
      ConnectionStatus.none => FilledButton.icon(
          onPressed: _busy ? null : () => _run((repository) => repository.request(widget.personId)),
          icon: icon ?? const Icon(Icons.person_add_alt_1),
          label: Text(l10n.connectButton),
        ),
      ConnectionStatus.requested => OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _run(
                    (repository) => repository.remove(widget.personId),
                    done: SnackBar(
                      content: Text(l10n.requestCancelled),
                      action: SnackBarAction(
                        label: l10n.undo,
                        onPressed: () => mounted ? _run((repository) => repository.request(widget.personId)) : null,
                      ),
                      // Undo is offered for a few seconds, then the bar goes away (with an action it would stay).
                      persist: false,
                    ),
                  ),
          icon: icon ?? const Icon(Icons.schedule),
          label: Text(l10n.requestedButton),
        ),
      ConnectionStatus.requestReceived => FilledButton.icon(
          onPressed: _busy ? null : () => _run((repository) => repository.accept(widget.personId)),
          icon: icon ?? const Icon(Icons.check),
          label: Text(l10n.acceptButton),
        ),
      ConnectionStatus.connected => OutlinedButton.icon(
          onPressed: _busy ? null : _confirmRemove,
          icon: icon ?? const Icon(Icons.people_alt_outlined),
          label: Text(l10n.connectedButton),
        ),
    };
  }
}

/// Follow or Following: see someone's posts without connecting.
class FollowButton extends ConsumerStatefulWidget {
  const FollowButton({super.key, required this.personId});

  final String personId;

  @override
  ConsumerState<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<FollowButton> {
  bool _busy = false;

  Future<void> _toggle(bool following) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final repository = ref.read(connectionsRepositoryProvider);
      await (following ? repository.unfollow(widget.personId) : repository.follow(widget.personId));
      if (mounted) ref.invalidate(isFollowingProvider(widget.personId));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final following = ref.watch(isFollowingProvider(widget.personId)).value;
    return OutlinedButton.icon(
      onPressed: following == null || _busy ? null : () => _toggle(following),
      icon: _busy ? const ButtonSpinner() : Icon(following == true ? Icons.check : Icons.add),
      label: Text(following == true ? l10n.followingButton : l10n.followButton),
    );
  }
}
