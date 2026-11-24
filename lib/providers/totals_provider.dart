import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repository_providers.dart';

final combinedTotalProvider =
    FutureProvider.family<int, String>((ref, idsKey) async {
  if (idsKey.isEmpty) return 0;
  final repo = ref.watch(groceryRepositoryProvider);
  final ids = idsKey.split(',').where((s) => s.isNotEmpty).toList();
  return repo.combinedTotal(ids);
});

String makeWeekIdsKey(Iterable<String> ids) {
  final list = ids.toList()..sort();
  return list.join(',');
}
