import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/data/local/database.dart';
import 'package:expense_tracker/data/local/local_grocery_repository.dart';
import 'package:expense_tracker/domain/grocery_repository.dart';
import 'package:expense_tracker/domain/models/item.dart';
import 'package:expense_tracker/domain/models/week.dart';
import 'package:expense_tracker/domain/models/week_summary.dart';

void main() {
  late AppDatabase db;
  late GroceryRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LocalGroceryRepository(db);
  });

  tearDown(() => db.close());

  group('Week CRUD', () {
    test('createWeek returns an open week with the given name', () async {
      final week = await repo.createWeek('Nov 23');
      expect(week.name, 'Nov 23');
      expect(week.isOpen, isTrue);
      expect(week.openedAt.isUtc, isTrue);
      expect(week.id, isNotEmpty);
    });

    test('getWeekSummaries(open: true) returns open weeks only', () async {
      await repo.createWeek('Week A');
      final b = await repo.createWeek('Week B');
      await repo.closeWeek(b.id);

      final open = await repo.getWeekSummaries(open: true);
      expect(open.length, 1);
      expect(open.first.week.name, 'Week A');
    });

    test('getWeekSummaries(open: false) returns closed weeks only', () async {
      final a = await repo.createWeek('Week A');
      await repo.createWeek('Week B');
      await repo.closeWeek(a.id);

      final closed = await repo.getWeekSummaries(open: false);
      expect(closed.length, 1);
      expect(closed.first.week.name, 'Week A');
    });

    test('getWeekSummaries sorted by openedAt descending', () async {
      await repo.createWeek('Older');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await repo.createWeek('Newer');

      final summaries = await repo.getWeekSummaries(open: true);
      expect(summaries.length, 2);
      expect(summaries[0].week.name, 'Newer');
      expect(summaries[1].week.name, 'Older');
    });

    test('closeWeek sets closedAt', () async {
      final week = await repo.createWeek('W');
      await repo.closeWeek(week.id);

      final closed = await repo.getWeekSummaries(open: false);
      expect(closed.length, 1);
      expect(closed.first.week.closedAt, isNotNull);
    });

    test('reopenWeek clears closedAt', () async {
      final week = await repo.createWeek('W');
      await repo.closeWeek(week.id);
      await repo.reopenWeek(week.id);

      final open = await repo.getWeekSummaries(open: true);
      expect(open.length, 1);
      expect(open.first.week.closedAt, isNull);
    });

    test('deleteWeek removes week and its items', () async {
      final week = await repo.createWeek('W');
      await repo.addItem(week.id, 'Milk', 350);
      await repo.addItem(week.id, 'Bread', 200);

      await repo.deleteWeek(week.id);

      final open = await repo.getWeekSummaries(open: true);
      expect(open, isEmpty);

      final items = await repo.getItems(week.id);
      expect(items, isEmpty);
    });
  });

  group('Item CRUD', () {
    test('addItem returns the created item', () async {
      final week = await repo.createWeek('W');
      final item = await repo.addItem(week.id, 'Eggs', 450);
      expect(item.name, 'Eggs');
      expect(item.amount, 450);
      expect(item.weekId, week.id);
      expect(item.addedAt.isUtc, isTrue);
    });

    test('getItems returns items sorted by addedAt ascending', () async {
      final week = await repo.createWeek('W');
      await repo.addItem(week.id, 'First', 100);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await repo.addItem(week.id, 'Second', 200);

      final items = await repo.getItems(week.id);
      expect(items.length, 2);
      expect(items[0].name, 'First');
      expect(items[1].name, 'Second');
    });

    test('updateItem changes name and amount', () async {
      final week = await repo.createWeek('W');
      final item = await repo.addItem(week.id, 'Milk', 300);

      final updated = await repo.updateItem(
        item.copyWith(name: 'Oat Milk', amount: 450),
      );
      expect(updated.name, 'Oat Milk');
      expect(updated.amount, 450);

      final items = await repo.getItems(week.id);
      expect(items.single.name, 'Oat Milk');
      expect(items.single.amount, 450);
    });

    test('deleteItem removes only that item', () async {
      final week = await repo.createWeek('W');
      final a = await repo.addItem(week.id, 'A', 100);
      await repo.addItem(week.id, 'B', 200);

      await repo.deleteItem(a.id);

      final items = await repo.getItems(week.id);
      expect(items.length, 1);
      expect(items.single.name, 'B');
    });
  });

  group('Totals', () {
    test('weekTotal sums item amounts', () async {
      final week = await repo.createWeek('W');
      await repo.addItem(week.id, 'A', 100);
      await repo.addItem(week.id, 'B', 250);

      expect(await repo.weekTotal(week.id), 350);
    });

    test('weekTotal returns 0 for empty week', () async {
      final week = await repo.createWeek('W');
      expect(await repo.weekTotal(week.id), 0);
    });

    test('combinedTotal sums across multiple weeks', () async {
      final w1 = await repo.createWeek('W1');
      final w2 = await repo.createWeek('W2');
      await repo.addItem(w1.id, 'A', 100);
      await repo.addItem(w2.id, 'B', 200);

      expect(await repo.combinedTotal([w1.id, w2.id]), 300);
    });

    test('combinedTotal returns 0 for empty list', () async {
      expect(await repo.combinedTotal([]), 0);
    });

    test('getWeekSummaries includes correct total and itemCount', () async {
      final week = await repo.createWeek('W');
      await repo.addItem(week.id, 'A', 100);
      await repo.addItem(week.id, 'B', 250);

      final summaries = await repo.getWeekSummaries(open: true);
      expect(summaries.single.total, 350);
      expect(summaries.single.itemCount, 2);
    });

    test('getWeekSummaries shows 0 total for empty week', () async {
      await repo.createWeek('W');

      final summaries = await repo.getWeekSummaries(open: true);
      expect(summaries.single.total, 0);
      expect(summaries.single.itemCount, 0);
    });
  });

  group('Domain model serialization', () {
    test('Week roundtrips through JSON', () async {
      final week = await repo.createWeek('Roundtrip');
      final json = week.toJson();
      final restored = Week.fromJson(json);
      expect(restored, week);
    });

    test('Item roundtrips through JSON', () async {
      final week = await repo.createWeek('W');
      final item = await repo.addItem(week.id, 'Eggs', 450);
      final json = item.toJson();
      final restored = Item.fromJson(json);
      expect(restored, item);
    });

    test('Closed Week roundtrips through JSON', () async {
      final week = await repo.createWeek('Closed RT');
      await repo.closeWeek(week.id);
      final closed =
          (await repo.getWeekSummaries(open: false)).single.week;
      final json = closed.toJson();
      final restored = Week.fromJson(json);
      expect(restored, closed);
    });

    test('WeekSummary roundtrips through JSON', () async {
      final week = await repo.createWeek('W');
      await repo.addItem(week.id, 'A', 100);
      final summary = (await repo.getWeekSummaries(open: true)).single;
      final json = summary.toJson();
      final restored = WeekSummary.fromJson(json);
      expect(restored, summary);
    });
  });
}
