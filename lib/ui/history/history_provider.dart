import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/week_summary.dart';
import '../../providers/repository_providers.dart';
import '../home/open_weeks_provider.dart';

final historyWeeksProvider =
    AsyncNotifierProvider<HistoryWeeksNotifier, List<WeekSummary>>(
  HistoryWeeksNotifier.new,
);

class HistoryWeeksNotifier extends AsyncNotifier<List<WeekSummary>> {
  @override
  Future<List<WeekSummary>> build() async {
    final repo = ref.watch(groceryRepositoryProvider);
    return repo.getWeekSummaries(open: false);
  }

  Future<void> reopenWeek(String weekId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.reopenWeek(weekId);
    ref.invalidateSelf();
    ref.invalidate(openWeeksProvider);
  }

  Future<void> deleteWeek(String weekId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.deleteWeek(weekId);
    ref.invalidateSelf();
    ref.invalidate(openWeeksProvider);
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}
