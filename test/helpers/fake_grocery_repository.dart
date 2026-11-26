import 'package:expense_tracker/domain/grocery_repository.dart';
import 'package:expense_tracker/domain/models/item.dart';
import 'package:expense_tracker/domain/models/month.dart';
import 'package:expense_tracker/domain/models/month_summary.dart';
import 'package:expense_tracker/domain/models/week.dart';
import 'package:expense_tracker/domain/models/week_summary.dart';

class FakeGroceryRepository implements GroceryRepository {
  final List<Week> weeks = [];
  final List<Item> items = [];
  final List<Month> months = [];

  @override
  Future<List<WeekSummary>> getWeekSummaries({required bool open}) async {
    final filtered = weeks.where((w) {
      if (open) return w.isOpen;
      return !w.isOpen && w.monthId == null;
    }).toList();
    filtered.sort((a, b) => b.openedAt.compareTo(a.openedAt));

    return filtered.map((w) {
      final weekItems = items.where((i) => i.weekId == w.id).toList();
      final total = weekItems.fold<int>(0, (sum, i) => sum + i.amount);
      return WeekSummary(week: w, total: total, itemCount: weekItems.length);
    }).toList();
  }

  @override
  Future<Week> createWeek(String name) async {
    final week = Week(
      id: 'w-${weeks.length + 1}',
      name: name,
      openedAt: DateTime.now().toUtc(),
    );
    weeks.add(week);
    return week;
  }

  @override
  Future<void> closeWeek(String weekId) async {
    final index = weeks.indexWhere((w) => w.id == weekId);
    if (index != -1) {
      weeks[index] =
          weeks[index].copyWith(closedAt: () => DateTime.now().toUtc());
    }
  }

  @override
  Future<void> reopenWeek(String weekId) async {
    final index = weeks.indexWhere((w) => w.id == weekId);
    if (index != -1) {
      if (weeks[index].belongsToMonth) {
        throw StateError('Cannot reopen a week that belongs to a month');
      }
      weeks[index] = weeks[index].copyWith(closedAt: () => null);
    }
  }

  @override
  Future<void> deleteWeek(String weekId) async {
    weeks.removeWhere((w) => w.id == weekId);
    items.removeWhere((i) => i.weekId == weekId);
  }

  @override
  Future<List<Item>> getItems(String weekId) async {
    return items.where((i) => i.weekId == weekId).toList();
  }

  @override
  Future<Item> addItem(String weekId, String name, int amount) async {
    final item = Item(
      id: 'item-${items.length + 1}',
      weekId: weekId,
      name: name,
      amount: amount,
      addedAt: DateTime.now().toUtc(),
    );
    items.add(item);
    return item;
  }

  @override
  Future<Item> updateItem(Item item) async {
    final index = items.indexWhere((i) => i.id == item.id);
    if (index != -1) items[index] = item;
    return item;
  }

  @override
  Future<void> deleteItem(String itemId) async {
    items.removeWhere((i) => i.id == itemId);
  }

  @override
  Future<int> weekTotal(String weekId) async {
    return items
        .where((i) => i.weekId == weekId)
        .fold<int>(0, (sum, i) => sum + i.amount);
  }

  @override
  Future<int> combinedTotal(List<String> weekIds) async {
    if (weekIds.isEmpty) return 0;
    return items
        .where((i) => weekIds.contains(i.weekId))
        .fold<int>(0, (sum, i) => sum + i.amount);
  }

  @override
  Future<MonthSummary> closeAsMonth({
    required List<String> weekIds,
    required String name,
    int? mealCount,
  }) async {
    if (weekIds.isEmpty) throw ArgumentError('weekIds cannot be empty');
    if (mealCount != null && mealCount < 1) {
      throw ArgumentError('mealCount must be at least 1');
    }
    for (final id in weekIds) {
      final w = weeks.firstWhere((w) => w.id == id);
      if (!w.isOpen || w.belongsToMonth) {
        throw StateError('Week is not open or already belongs to a month');
      }
    }

    final now = DateTime.now().toUtc();
    final monthId = 'm-${months.length + 1}';
    final month = Month(
      id: monthId,
      name: name,
      mealCount: mealCount,
      closedAt: now,
    );
    months.add(month);

    final groupedWeeks = <WeekSummary>[];
    for (final id in weekIds) {
      final idx = weeks.indexWhere((w) => w.id == id);
      weeks[idx] = weeks[idx].copyWith(
        closedAt: () => now,
        monthId: () => monthId,
      );
      final weekItems = items.where((i) => i.weekId == id).toList();
      final total = weekItems.fold<int>(0, (sum, i) => sum + i.amount);
      groupedWeeks.add(
        WeekSummary(week: weeks[idx], total: total, itemCount: weekItems.length),
      );
    }

    return MonthSummary(month: month, weeks: groupedWeeks);
  }

  @override
  Future<List<MonthSummary>> getMonthSummaries() async {
    final list = <MonthSummary>[];
    for (final m in months) {
      final mWeeks = weeks.where((w) => w.monthId == m.id).toList();
      mWeeks.sort((a, b) => b.openedAt.compareTo(a.openedAt));
      final wSummaries = mWeeks.map((w) {
        final wItems = items.where((i) => i.weekId == w.id).toList();
        final total = wItems.fold<int>(0, (sum, i) => sum + i.amount);
        return WeekSummary(week: w, total: total, itemCount: wItems.length);
      }).toList();
      list.add(MonthSummary(month: m, weeks: wSummaries));
    }
    list.sort((a, b) => b.month.closedAt.compareTo(a.month.closedAt));
    return list;
  }

  @override
  Future<void> updateMonthMeals({
    required String monthId,
    required int? mealCount,
  }) async {
    if (mealCount != null && mealCount < 1) {
      throw ArgumentError('mealCount must be at least 1');
    }
    final idx = months.indexWhere((m) => m.id == monthId);
    if (idx != -1) {
      months[idx] = months[idx].copyWith(mealCount: () => mealCount);
    }
  }

  @override
  Future<void> reopenMonth(String monthId) async {
    for (var i = 0; i < weeks.length; i++) {
      if (weeks[i].monthId == monthId) {
        weeks[i] = weeks[i].copyWith(
          closedAt: () => null,
          monthId: () => null,
        );
      }
    }
    months.removeWhere((m) => m.id == monthId);
  }

  @override
  Future<void> deleteMonth(String monthId) async {
    final mWeeks =
        weeks.where((w) => w.monthId == monthId).map((w) => w.id).toSet();
    items.removeWhere((i) => mWeeks.contains(i.weekId));
    weeks.removeWhere((w) => w.monthId == monthId);
    months.removeWhere((m) => m.id == monthId);
  }
}
