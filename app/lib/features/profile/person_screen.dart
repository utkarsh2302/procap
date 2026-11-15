import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../chat/chat_repository.dart';
import '../network/connect_button.dart';
import '../portfolio/portfolio_section.dart';
import 'profile_providers.dart';
import 'profile_view.dart';

/// Someone else's profile: what they chose to show, nothing private, and no editing. Connect and Message at the
/// bottom, like Facebook's Add friend and Message.
class PersonScreen extends ConsumerWidget {
  const PersonScreen({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(personProfileProvider(userId));
    final isMe = userId == ref.watch(authServiceProvider).currentUserId;
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: profile.value != null && !isMe
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x2, Spacing.x4, Spacing.x4),
                child: Row(
                  children: [
                    Expanded(child: ConnectButton(personId: userId)),
                    const SizedBox(width: Spacing.x2),
                    Expanded(child: _MessageButton(userId: userId)),
                  ],
                ),
              ),
            )
          : null,
      body: switch (profile) {
        AsyncData(value: final profile?) => ListView(
            padding: const EdgeInsets.all(Spacing.x6),
            children: [
              ProfileView(profile: profile),
              if (!isMe) ...[const SizedBox(height: Spacing.x4), Align(alignment: Alignment.centerLeft, child: FollowButton(personId: userId))],
              const SizedBox(height: Spacing.x6),
              PortfolioSection(userId: userId, isMine: isMe),
            ],
          ),
        AsyncData() => Center(child: Text(l10n.profileNotFound)),
        AsyncError(:final error) => Center(child: Text(friendlyErrorMessage(error, l10n))),
        _ => ListView(padding: const EdgeInsets.all(Spacing.x6), children: const [ProfileViewSkeleton()]),
      },
    );
  }
}

/// Opens the chat with this person (creating it the first time).
class _MessageButton extends ConsumerStatefulWidget {
  const _MessageButton({required this.userId});

  final String userId;

  @override
  ConsumerState<_MessageButton> createState() => _MessageButtonState();
}

class _MessageButtonState extends ConsumerState<_MessageButton> {
  bool _opening = false;

  Future<void> _openChat() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _opening = true);
    try {
      final conversationId = await ref.read(chatRepositoryProvider).startDirectChat(widget.userId);
      if (mounted) await context.push('/chats/$conversationId');
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: _opening ? null : _openChat,
        icon: _opening ? const ButtonSpinner() : const Icon(Icons.chat_bubble_outline),
        label: Text(AppLocalizations.of(context).messageButton),
      );
}
