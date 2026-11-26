import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/month_summary.dart';
import '../../providers/repository_providers.dart';
import '../home/open_weeks_provider.dart';
import 'history_provider.dart';

final monthSummariesProvider =
    AsyncNotifierProvider<MonthSummariesNotifier, List<MonthSummary>>(
  MonthSummariesNotifier.new,
);

class MonthSummariesNotifier extends AsyncNotifier<List<MonthSummary>> {
  @override
  Future<List<MonthSummary>> build() async {
    final repo = ref.watch(groceryRepositoryProvider);
    return repo.getMonthSummaries();
  }

  Future<void> updateMonthMeals(String monthId, int? mealCount) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.updateMonthMeals(monthId: monthId, mealCount: mealCount);
    ref.invalidateSelf();
    await future;
  }

  Future<void> reopenMonth(String monthId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.reopenMonth(monthId);
    ref.invalidateSelf();
    ref.invalidate(openWeeksProvider);
    ref.invalidate(historyWeeksProvider);
    await future;
  }

  Future<void> deleteMonth(String monthId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.deleteMonth(monthId);
    ref.invalidateSelf();
    ref.invalidate(historyWeeksProvider);
    await future;
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}
