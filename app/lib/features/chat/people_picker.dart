import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../network/network_providers.dart';
import '../profile/profile_photo.dart';
import '../../core/widgets/load_more_footer.dart';

/// The reader's connections with a tick box each, loading more while scrolling. People in [exclude] are left out.
class ConnectionsPicker extends ConsumerWidget {
  const ConnectionsPicker({super.key, required this.selected, required this.onChanged, this.exclude = const {}});

  final Set<String> selected;
  final void Function(String personId, bool chosen) onChanged;
  final Set<String> exclude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(myConnectionsProvider)) {
      AsyncValue(:final value?) when value.items.isEmpty =>
        SliverToBoxAdapter(child: ListTile(title: Text(l10n.noConnections))),
      AsyncValue(:final value?) => SliverList.builder(
          itemCount: value.items.length + 1,
          itemBuilder: (context, index) {
            if (index == value.items.length) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 96),
                child: LoadMoreFooter(
                  hasMore: value.hasMore,
                  error: value.loadMoreError,
                  onLoadMore: ref.read(myConnectionsProvider.notifier).loadMore,
                ),
              );
            }
            final person = value.items[index];
            if (exclude.contains(person.id)) return const SizedBox.shrink();
            return CheckboxListTile(
              value: selected.contains(person.id),
              onChanged: (chosen) => onChanged(person.id, chosen ?? false),
              secondary: ProfileAvatar(photoPath: person.photoPath, radius: 20),
              title: Text(person.fullName),
            );
          },
        ),
      AsyncValue(:final error?) => SliverToBoxAdapter(child: ListTile(title: Text(friendlyErrorMessage(error, l10n)))),
      _ => const SliverToBoxAdapter(child: SkeletonList()),
    };
  }
}
