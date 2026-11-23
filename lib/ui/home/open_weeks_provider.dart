import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/week_summary.dart';
import '../../providers/repository_providers.dart';

final openWeeksProvider =
    AsyncNotifierProvider<OpenWeeksNotifier, List<WeekSummary>>(
  OpenWeeksNotifier.new,
);

class OpenWeeksNotifier extends AsyncNotifier<List<WeekSummary>> {
  @override
  Future<List<WeekSummary>> build() async {
    final repo = ref.watch(groceryRepositoryProvider);
    return repo.getWeekSummaries(open: true);
  }

  Future<void> createWeek(String name) async {
    final repo = ref.read(groceryRepositoryProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.createWeek(name);
      return repo.getWeekSummaries(open: true);
    });
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}
