import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../friendly_error_message.dart';
import 'skeleton.dart';

/// The end of a paged list. Built when scrolled near: loads the next page. After a failed page it offers Try again
/// instead, so a list never retries on its own without end.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({super.key, required this.hasMore, required this.error, required this.onLoadMore});

  final bool hasMore;
  final Object? error;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (error case final error?) {
      final l10n = AppLocalizations.of(context);
      return TextButton(onPressed: onLoadMore, child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'));
    }
    if (!hasMore) return const SizedBox.shrink();
    WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
    return const SkeletonList(rows: 2);
  }
}
