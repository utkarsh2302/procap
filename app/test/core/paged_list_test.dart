import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/paged_list.dart';

/// Numbers 0..[total), three at a time; fails while [failing].
class _Numbers extends PagedListController<int> {
  _Numbers(this.total);

  final int total;
  static bool failing = false;

  @override
  int get pageSize => 3;

  @override
  Future<List<int>> fetchPage(int? after) async {
    if (failing) throw StateError('offline');
    final start = after == null ? 0 : after + 1;
    return [for (var n = start; n < total && n < start + pageSize; n++) n];
  }
}

final _numbers = AsyncNotifierProvider.autoDispose.family<_Numbers, PagedList<int>, int>(_Numbers.new);

void main() {
  test('pages continue after the last item, and stop when a short page comes', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final sub = container.listen(_numbers(7), (_, _) {});
    addTearDown(sub.close);

    await container.read(_numbers(7).future);
    await container.read(_numbers(7).notifier).loadMore();
    await container.read(_numbers(7).notifier).loadMore();
    await container.read(_numbers(7).notifier).loadMore();

    final list = container.read(_numbers(7)).value!;
    expect(list.items, [0, 1, 2, 3, 4, 5, 6]);
    expect(list.hasMore, isFalse);
  });

  test('a failed page keeps what was loaded and can be tried again', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final sub = container.listen(_numbers(9), (_, _) {});
    addTearDown(sub.close);
    await container.read(_numbers(9).future);

    _Numbers.failing = true;
    await container.read(_numbers(9).notifier).loadMore();
    expect(container.read(_numbers(9)).value!.loadMoreError, isA<StateError>());
    expect(container.read(_numbers(9)).value!.items, [0, 1, 2]);

    _Numbers.failing = false;
    await container.read(_numbers(9).notifier).loadMore();
    expect(container.read(_numbers(9)).value!.items, [0, 1, 2, 3, 4, 5]);
    expect(container.read(_numbers(9)).value!.loadMoreError, isNull);
  });

  test('updateWhere changes matching items only; append skips one a page already brought', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final sub = container.listen(_numbers(3), (_, _) {});
    addTearDown(sub.close);
    await container.read(_numbers(3).future);
    final notifier = container.read(_numbers(3).notifier);

    notifier.updateWhere((n) => n == 1, (n) => 10);
    notifier.append(2, isSame: (n) => n == 2);
    notifier.append(4, isSame: (n) => n == 4);

    expect(container.read(_numbers(3)).value!.items, [0, 10, 2, 4]);
  });
}
