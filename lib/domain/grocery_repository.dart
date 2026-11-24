import 'models/item.dart';
import 'models/month_summary.dart';
import 'models/week.dart';
import 'models/week_summary.dart';

abstract class GroceryRepository {
  Future<List<WeekSummary>> getWeekSummaries({required bool open});
  Future<Week> createWeek(String name);
  Future<void> closeWeek(String weekId);
  Future<void> reopenWeek(String weekId);
  Future<void> deleteWeek(String weekId);

  Future<List<Item>> getItems(String weekId);
  Future<Item> addItem(String weekId, String name, int amount);
  Future<Item> updateItem(Item item);
  Future<void> deleteItem(String itemId);

  Future<int> weekTotal(String weekId);
  Future<int> combinedTotal(List<String> weekIds);

  Future<MonthSummary> closeAsMonth({
    required List<String> weekIds,
    required String name,
    required int mealCount,
  });
  Future<List<MonthSummary>> getMonthSummaries();
  Future<void> updateMonthMeals({
    required String monthId,
    required int mealCount,
  });
  Future<void> reopenMonth(String monthId);
  Future<void> deleteMonth(String monthId);
}
