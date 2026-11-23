import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/item.dart';
import '../../providers/repository_providers.dart';
import '../history/history_provider.dart';
import '../home/open_weeks_provider.dart';

final weekItemsProvider =
    FutureProvider.family<List<Item>, String>((ref, weekId) async {
  final repo = ref.watch(groceryRepositoryProvider);
  return repo.getItems(weekId);
});

final weekDetailControllerProvider = Provider((ref) => WeekDetailController(ref));

class WeekDetailController {
  final Ref ref;

  WeekDetailController(this.ref);

  Future<void> addItem(String weekId, String name, int amount) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.addItem(weekId, name, amount);
    ref.invalidate(weekItemsProvider(weekId));
    ref.invalidate(openWeeksProvider);
  }

  Future<void> updateItem(String weekId, Item item) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.updateItem(item);
    ref.invalidate(weekItemsProvider(weekId));
    ref.invalidate(openWeeksProvider);
  }

  Future<void> deleteItem(String weekId, String itemId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.deleteItem(itemId);
    ref.invalidate(weekItemsProvider(weekId));
    ref.invalidate(openWeeksProvider);
  }

  Future<void> restoreItem(String weekId, Item item) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.addItem(weekId, item.name, item.amount);
    ref.invalidate(weekItemsProvider(weekId));
    ref.invalidate(openWeeksProvider);
  }

  Future<void> closeWeek(String weekId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.closeWeek(weekId);
    ref.invalidate(openWeeksProvider);
    ref.invalidate(historyWeeksProvider);
  }

  Future<void> reopenWeek(String weekId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.reopenWeek(weekId);
    ref.invalidate(openWeeksProvider);
    ref.invalidate(historyWeeksProvider);
  }

  Future<void> deleteWeek(String weekId) async {
    final repo = ref.read(groceryRepositoryProvider);
    await repo.deleteWeek(weekId);
    ref.invalidate(openWeeksProvider);
    ref.invalidate(historyWeeksProvider);
  }
}
