import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'package:expense_tracker/data/local/database.dart';
import 'package:expense_tracker/data/local/local_grocery_repository.dart';
import 'package:expense_tracker/domain/grocery_repository.dart';
import 'package:expense_tracker/domain/models/item.dart';
import 'package:expense_tracker/domain/models/month.dart';
import 'package:expense_tracker/domain/models/month_summary.dart';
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

    test('Month roundtrips through JSON (with and without mealCount)', () {
      final month = Month(
        id: 'm-1',
        name: 'Nov 2026',
        mealCount: 60,
        closedAt: DateTime.now().toUtc(),
      );
      expect(Month.fromJson(month.toJson()), month);

      final monthNoMeals = Month(
        id: 'm-2',
        name: 'Dec 2026',
        mealCount: null,
        closedAt: DateTime.now().toUtc(),
      );
      expect(Month.fromJson(monthNoMeals.toJson()), monthNoMeals);
    });
  });

  group('Month operations & Per-meal calculations', () {
    test('closeAsMonth groups open weeks and creates month', () async {
      final w1 = await repo.createWeek('W1');
      final w2 = await repo.createWeek('W2');
      await repo.addItem(w1.id, 'Item 1', 1000);
      await repo.addItem(w2.id, 'Item 2', 2000);

      final summary = await repo.closeAsMonth(
        weekIds: [w1.id, w2.id],
        name: 'Nov 2026',
        mealCount: 15,
      );

      expect(summary.month.name, 'Nov 2026');
      expect(summary.month.mealCount, 15);
      expect(summary.total, 3000);
      expect(summary.perMeal, 200); // 3000 / 15
      expect(summary.weeks.length, 2);

      // Open weeks should now be empty
      final openWeeks = await repo.getWeekSummaries(open: true);
      expect(openWeeks, isEmpty);

      // Standalone closed weeks should also be empty since weeks have monthId
      final standaloneClosed = await repo.getWeekSummaries(open: false);
      expect(standaloneClosed, isEmpty);

      // Month summaries should return the created month
      final months = await repo.getMonthSummaries();
      expect(months.length, 1);
      expect(months.first.month.name, 'Nov 2026');
      expect(months.first.total, 3000);
      expect(months.first.perMeal, 200);
    });

    test('closeAsMonth without mealCount stores null and returns null perMeal',
        () async {
      final w1 = await repo.createWeek('W1');
      await repo.addItem(w1.id, 'Item 1', 1500);

      final summary = await repo.closeAsMonth(
        weekIds: [w1.id],
        name: 'Dec 2026',
      );

      expect(summary.month.mealCount, isNull);
      expect(summary.total, 1500);
      expect(summary.perMeal, isNull);

      final fetched = (await repo.getMonthSummaries()).single;
      expect(fetched.month.mealCount, isNull);
      expect(fetched.perMeal, isNull);
    });

    test('perMeal rounding uses integer half-up (1,245,000 / 80 = 15,563)', () {
      final month = Month(
        id: 'm-test',
        name: 'Test Month',
        mealCount: 80,
        closedAt: DateTime.now().toUtc(),
      );
      final week = Week(
        id: 'w-1',
        name: 'W1',
        openedAt: DateTime.now().toUtc(),
      );
      final summary = MonthSummary(
        month: month,
        weeks: [WeekSummary(week: week, total: 1245000, itemCount: 1)],
      );

      expect(summary.total, 1245000);
      // (2 * 1245000 + 80) ~/ 160 = 2490080 ~/ 160 = 15563
      expect(summary.perMeal, 15563);
    });

    test('null or zero/negative meals returns null perMeal', () {
      final monthNull = Month(
        id: 'm-null',
        name: 'Null Meals',
        mealCount: null,
        closedAt: DateTime.now().toUtc(),
      );
      expect(MonthSummary(month: monthNull, weeks: []).perMeal, isNull);

      final monthZero = Month(
        id: 'm-zero',
        name: 'Zero Meals',
        mealCount: 0,
        closedAt: DateTime.now().toUtc(),
      );
      expect(MonthSummary(month: monthZero, weeks: []).perMeal, isNull);
    });

    test('closeAsMonth is atomic and rejects closed/empty/invalid input',
        () async {
      // Empty weekIds
      expect(
        () => repo.closeAsMonth(weekIds: [], name: 'M', mealCount: 10),
        throwsArgumentError,
      );

      // Meal count < 1
      final w1 = await repo.createWeek('W1');
      expect(
        () => repo.closeAsMonth(weekIds: [w1.id], name: 'M', mealCount: 0),
        throwsArgumentError,
      );

      // Non-existent weekId
      expect(
        () => repo.closeAsMonth(
          weekIds: [w1.id, 'non-existent-id'],
          name: 'M',
          mealCount: 10,
        ),
        throwsArgumentError,
      );

      // Already closed week
      final w2 = await repo.createWeek('W2');
      await repo.closeWeek(w2.id);
      expect(
        () => repo.closeAsMonth(
          weekIds: [w1.id, w2.id],
          name: 'M',
          mealCount: 10,
        ),
        throwsStateError,
      );

      // Verify w1 remains untouched (still open) due to atomicity
      final open = await repo.getWeekSummaries(open: true);
      expect(open.map((w) => w.week.id), contains(w1.id));
      expect(await repo.getMonthSummaries(), isEmpty);
    });

    test('reopenWeek refuses weeks that belong to a month', () async {
      final w1 = await repo.createWeek('W1');
      await repo.closeAsMonth(
        weekIds: [w1.id],
        name: 'M',
        mealCount: 10,
      );

      expect(
        () => repo.reopenWeek(w1.id),
        throwsStateError,
      );
    });

    test('updateMonthMeals sets, modifies, and clears mealCount',
        () async {
      final w1 = await repo.createWeek('W1');
      await repo.addItem(w1.id, 'Item', 1200);
      final summary = await repo.closeAsMonth(
        weekIds: [w1.id],
        name: 'M',
        mealCount: 6,
      );

      expect(summary.perMeal, 200);

      await repo.updateMonthMeals(monthId: summary.month.id, mealCount: 4);
      var updated = (await repo.getMonthSummaries()).single;
      expect(updated.month.mealCount, 4);
      expect(updated.perMeal, 300); // 1200 / 4

      // Clear meals with null
      await repo.updateMonthMeals(monthId: summary.month.id, mealCount: null);
      updated = (await repo.getMonthSummaries()).single;
      expect(updated.month.mealCount, isNull);
      expect(updated.perMeal, isNull);

      // Set meals again
      await repo.updateMonthMeals(monthId: summary.month.id, mealCount: 3);
      updated = (await repo.getMonthSummaries()).single;
      expect(updated.month.mealCount, 3);
      expect(updated.perMeal, 400);

      // Reject invalid meal count
      expect(
        () => repo.updateMonthMeals(monthId: summary.month.id, mealCount: 0),
        throwsArgumentError,
      );
    });

    test('reopenMonth clears monthId and closedAt and deletes month row',
        () async {
      final w1 = await repo.createWeek('W1');
      final w2 = await repo.createWeek('W2');
      final summary = await repo.closeAsMonth(
        weekIds: [w1.id, w2.id],
        name: 'Nov',
        mealCount: 20,
      );

      await repo.reopenMonth(summary.month.id);

      // Month is gone
      expect(await repo.getMonthSummaries(), isEmpty);

      // Weeks are back to open
      final openWeeks = await repo.getWeekSummaries(open: true);
      expect(openWeeks.length, 2);
      for (final s in openWeeks) {
        expect(s.week.isOpen, isTrue);
        expect(s.week.monthId, isNull);
      }
    });

    test('deleteMonth deletes month, its weeks, and all their items', () async {
      final w1 = await repo.createWeek('W1');
      final w2 = await repo.createWeek('W2');
      await repo.addItem(w1.id, 'Item 1', 500);
      await repo.addItem(w2.id, 'Item 2', 600);

      final summary = await repo.closeAsMonth(
        weekIds: [w1.id, w2.id],
        name: 'Nov',
        mealCount: 10,
      );

      await repo.deleteMonth(summary.month.id);

      expect(await repo.getMonthSummaries(), isEmpty);
      expect(await repo.getWeekSummaries(open: true), isEmpty);
      expect(await repo.getWeekSummaries(open: false), isEmpty);
      expect(await repo.getItems(w1.id), isEmpty);
      expect(await repo.getItems(w2.id), isEmpty);
    });

    test('migration v1->v2 preserves data and adds months table and monthId column',
        () async {
      // Create a native sqlite in-memory db with v1 schema directly
      final rawSqlite = sqlite.sqlite3.openInMemory();

      // Execute schema v1 DDL
      rawSqlite.execute('PRAGMA user_version = 1;');
      rawSqlite.execute('''
        CREATE TABLE "weeks" (
          "id" TEXT NOT NULL PRIMARY KEY,
          "name" TEXT NOT NULL,
          "opened_at" INTEGER NOT NULL,
          "closed_at" INTEGER
        );
      ''');
      rawSqlite.execute('''
        CREATE TABLE "items" (
          "id" TEXT NOT NULL PRIMARY KEY,
          "week_id" TEXT NOT NULL,
          "name" TEXT NOT NULL,
          "amount" INTEGER NOT NULL,
          "added_at" INTEGER NOT NULL,
          FOREIGN KEY ("week_id") REFERENCES "weeks" ("id")
        );
      ''');

      // Insert pre-existing v1 data
      rawSqlite.execute('''
        INSERT INTO "weeks" ("id", "name", "opened_at", "closed_at")
        VALUES ('v1-week', 'Existing V1 Week', 1700000000, NULL);
      ''');
      rawSqlite.execute('''
        INSERT INTO "items" ("id", "week_id", "name", "amount", "added_at")
        VALUES ('v1-item', 'v1-week', 'Apples', 450, 1700000005);
      ''');

      // Now open AppDatabase with migration strategy on this database
      final migratedDb = AppDatabase(NativeDatabase.opened(rawSqlite));
      final migratedRepo = LocalGroceryRepository(migratedDb);

      // Existing data must be preserved
      final openWeeks = await migratedRepo.getWeekSummaries(open: true);
      expect(openWeeks.length, 1);
      expect(openWeeks.first.week.id, 'v1-week');
      expect(openWeeks.first.week.name, 'Existing V1 Week');
      expect(openWeeks.first.week.monthId, isNull);
      expect(openWeeks.first.total, 450);

      // New v2 tables and columns work properly
      final monthSummary = await migratedRepo.closeAsMonth(
        weekIds: ['v1-week'],
        name: 'Migrated Month',
        mealCount: 2,
      );
      expect(monthSummary.month.name, 'Migrated Month');
      expect(monthSummary.weeks.single.week.id, 'v1-week');

      await migratedDb.close();
    });

    test('migration v2->v3 makes meal_count nullable and preserves existing months',
        () async {
      final rawSqlite = sqlite.sqlite3.openInMemory();
      rawSqlite.execute('PRAGMA user_version = 2;');
      rawSqlite.execute('''
        CREATE TABLE "months" (
          "id" TEXT NOT NULL PRIMARY KEY,
          "name" TEXT NOT NULL,
          "meal_count" INTEGER NOT NULL,
          "closed_at" INTEGER NOT NULL
        );
      ''');
      rawSqlite.execute('''
        CREATE TABLE "weeks" (
          "id" TEXT NOT NULL PRIMARY KEY,
          "name" TEXT NOT NULL,
          "opened_at" INTEGER NOT NULL,
          "closed_at" INTEGER,
          "month_id" TEXT REFERENCES "months" ("id")
        );
      ''');
      rawSqlite.execute('''
        CREATE TABLE "items" (
          "id" TEXT NOT NULL PRIMARY KEY,
          "week_id" TEXT NOT NULL REFERENCES "weeks" ("id"),
          "name" TEXT NOT NULL,
          "amount" INTEGER NOT NULL,
          "added_at" INTEGER NOT NULL
        );
      ''');

      rawSqlite.execute('''
        INSERT INTO "months" ("id", "name", "meal_count", "closed_at")
        VALUES ('v2-month', 'Existing V2 Month', 40, 1700000010);
      ''');
      rawSqlite.execute('''
        INSERT INTO "weeks" ("id", "name", "opened_at", "closed_at", "month_id")
        VALUES ('v2-week', 'Existing V2 Week', 1700000000, 1700000010, 'v2-month');
      ''');
      rawSqlite.execute('''
        INSERT INTO "items" ("id", "week_id", "name", "amount", "added_at")
        VALUES ('v2-item', 'v2-week', 'Bread', 400, 1700000005);
      ''');

      final migratedDb = AppDatabase(NativeDatabase.opened(rawSqlite));
      final migratedRepo = LocalGroceryRepository(migratedDb);

      final months = await migratedRepo.getMonthSummaries();
      expect(months.length, 1);
      expect(months.first.month.name, 'Existing V2 Month');
      expect(months.first.month.mealCount, 40);
      expect(months.first.total, 400);

      // Now clearing mealCount (setting to NULL) works on migrated table
      await migratedRepo.updateMonthMeals(
        monthId: 'v2-month',
        mealCount: null,
      );
      final cleared = (await migratedRepo.getMonthSummaries()).single;
      expect(cleared.month.mealCount, isNull);
      expect(cleared.perMeal, isNull);

      await migratedDb.close();
    });
  });
}
