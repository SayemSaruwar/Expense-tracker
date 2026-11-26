import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/grocery_repository.dart';
import '../../domain/models/item.dart';
import '../../domain/models/month.dart';
import '../../domain/models/month_summary.dart';
import '../../domain/models/week.dart';
import '../../domain/models/week_summary.dart';
import 'database.dart';

class LocalGroceryRepository implements GroceryRepository {
  final AppDatabase _db;
  static const _uuid = Uuid();

  LocalGroceryRepository(this._db);

  Item _itemFromRow(ItemRow row) => Item(
        id: row.id,
        weekId: row.weekId,
        name: row.name,
        amount: row.amount,
        addedAt: row.addedAt.toUtc(),
      );

  @override
  Future<List<WeekSummary>> getWeekSummaries({required bool open}) async {
    final w = _db.weeks;
    final i = _db.items;

    final query = _db.selectOnly(w)
      ..addColumns([
        w.id,
        w.name,
        w.openedAt,
        w.closedAt,
        w.monthId,
        i.amount.sum(),
        i.id.count(),
      ])
      ..join([
        leftOuterJoin(i, i.weekId.equalsExp(w.id)),
      ]);

    if (open) {
      query.where(w.closedAt.isNull());
    } else {
      query.where(w.closedAt.isNotNull() & w.monthId.isNull());
    }

    query
      ..groupBy([w.id, w.name, w.openedAt, w.closedAt, w.monthId])
      ..orderBy([OrderingTerm.desc(w.openedAt)]);

    final rows = await query.get();

    return rows.map((row) {
      final week = Week(
        id: row.read(w.id)!,
        name: row.read(w.name)!,
        openedAt: row.read(w.openedAt)!.toUtc(),
        closedAt: row.read(w.closedAt)?.toUtc(),
        monthId: row.read(w.monthId),
      );
      return WeekSummary(
        week: week,
        total: row.read(i.amount.sum()) ?? 0,
        itemCount: row.read(i.id.count()) ?? 0,
      );
    }).toList();
  }

  @override
  Future<Week> createWeek(String name) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    await _db.into(_db.weeks).insert(
          WeeksCompanion.insert(id: id, name: name, openedAt: now),
        );
    return Week(id: id, name: name, openedAt: now);
  }

  @override
  Future<void> closeWeek(String weekId) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.weeks)..where((w) => w.id.equals(weekId)))
        .write(WeeksCompanion(closedAt: Value(now)));
  }

  @override
  Future<void> reopenWeek(String weekId) async {
    final week = await (_db.select(_db.weeks)..where((w) => w.id.equals(weekId)))
        .getSingleOrNull();
    if (week != null && week.monthId != null) {
      throw StateError('Cannot reopen a week that belongs to a month');
    }
    await (_db.update(_db.weeks)..where((w) => w.id.equals(weekId)))
        .write(const WeeksCompanion(closedAt: Value(null)));
  }

  @override
  Future<void> deleteWeek(String weekId) async {
    await _db.transaction(() async {
      await (_db.delete(_db.items)..where((i) => i.weekId.equals(weekId)))
          .go();
      await (_db.delete(_db.weeks)..where((w) => w.id.equals(weekId))).go();
    });
  }

  @override
  Future<List<Item>> getItems(String weekId) async {
    final query = _db.select(_db.items)
      ..where((i) => i.weekId.equals(weekId))
      ..orderBy([(i) => OrderingTerm.asc(i.addedAt)]);
    final rows = await query.get();
    return rows.map(_itemFromRow).toList();
  }

  @override
  Future<Item> addItem(String weekId, String name, int amount) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    await _db.into(_db.items).insert(
          ItemsCompanion.insert(
            id: id,
            weekId: weekId,
            name: name,
            amount: amount,
            addedAt: now,
          ),
        );
    return Item(id: id, weekId: weekId, name: name, amount: amount, addedAt: now);
  }

  @override
  Future<Item> updateItem(Item item) async {
    await (_db.update(_db.items)..where((i) => i.id.equals(item.id))).write(
      ItemsCompanion(
        name: Value(item.name),
        amount: Value(item.amount),
      ),
    );
    return item;
  }

  @override
  Future<void> deleteItem(String itemId) async {
    await (_db.delete(_db.items)..where((i) => i.id.equals(itemId))).go();
  }

  @override
  Future<int> weekTotal(String weekId) async {
    final i = _db.items;
    final query = _db.selectOnly(i)
      ..addColumns([i.amount.sum()])
      ..where(i.weekId.equals(weekId));
    final row = await query.getSingle();
    return row.read(i.amount.sum()) ?? 0;
  }

  @override
  Future<int> combinedTotal(List<String> weekIds) async {
    if (weekIds.isEmpty) return 0;
    final i = _db.items;
    final query = _db.selectOnly(i)
      ..addColumns([i.amount.sum()])
      ..where(i.weekId.isIn(weekIds));
    final row = await query.getSingle();
    return row.read(i.amount.sum()) ?? 0;
  }

  @override
  Future<MonthSummary> closeAsMonth({
    required List<String> weekIds,
    required String name,
    int? mealCount,
  }) async {
    if (weekIds.isEmpty) {
      throw ArgumentError('weekIds cannot be empty');
    }
    if (mealCount != null && mealCount < 1) {
      throw ArgumentError('mealCount must be at least 1');
    }

    return await _db.transaction(() async {
      final existingWeeks = await (_db.select(_db.weeks)
            ..where((w) => w.id.isIn(weekIds)))
          .get();
      if (existingWeeks.length != weekIds.length) {
        throw ArgumentError('One or more weekIds do not exist');
      }
      for (final w in existingWeeks) {
        if (w.closedAt != null || w.monthId != null) {
          throw StateError(
              'Week "${w.name}" is already closed or already belongs to a month');
        }
      }

      final now = DateTime.now().toUtc();
      final monthId = _uuid.v4();

      await _db.into(_db.months).insert(
            MonthsCompanion.insert(
              id: monthId,
              name: name,
              mealCount: Value(mealCount),
              closedAt: now,
            ),
          );

      await (_db.update(_db.weeks)..where((w) => w.id.isIn(weekIds))).write(
        WeeksCompanion(
          closedAt: Value(now),
          monthId: Value(monthId),
        ),
      );

      final month = Month(
        id: monthId,
        name: name,
        mealCount: mealCount,
        closedAt: now,
      );

      final weekSummaries = <WeekSummary>[];
      for (final w in existingWeeks) {
        final total = await weekTotal(w.id);
        final items = await getItems(w.id);
        weekSummaries.add(WeekSummary(
          week: Week(
            id: w.id,
            name: w.name,
            openedAt: w.openedAt.toUtc(),
            closedAt: now,
            monthId: monthId,
          ),
          total: total,
          itemCount: items.length,
        ));
      }
      weekSummaries.sort((a, b) => b.week.openedAt.compareTo(a.week.openedAt));

      return MonthSummary(month: month, weeks: weekSummaries);
    });
  }

  @override
  Future<List<MonthSummary>> getMonthSummaries() async {
    final monthRows = await (_db.select(_db.months)
          ..orderBy([(m) => OrderingTerm.desc(m.closedAt)]))
        .get();

    final summaries = <MonthSummary>[];
    for (final mRow in monthRows) {
      final month = Month(
        id: mRow.id,
        name: mRow.name,
        mealCount: mRow.mealCount,
        closedAt: mRow.closedAt.toUtc(),
      );

      final w = _db.weeks;
      final i = _db.items;
      final query = _db.selectOnly(w)
        ..addColumns([
          w.id,
          w.name,
          w.openedAt,
          w.closedAt,
          w.monthId,
          i.amount.sum(),
          i.id.count(),
        ])
        ..join([
          leftOuterJoin(i, i.weekId.equalsExp(w.id)),
        ])
        ..where(w.monthId.equals(mRow.id))
        ..groupBy([w.id, w.name, w.openedAt, w.closedAt, w.monthId])
        ..orderBy([OrderingTerm.desc(w.openedAt)]);

      final rows = await query.get();
      final weekSummaries = rows.map((row) {
        final week = Week(
          id: row.read(w.id)!,
          name: row.read(w.name)!,
          openedAt: row.read(w.openedAt)!.toUtc(),
          closedAt: row.read(w.closedAt)?.toUtc(),
          monthId: row.read(w.monthId),
        );
        return WeekSummary(
          week: week,
          total: row.read(i.amount.sum()) ?? 0,
          itemCount: row.read(i.id.count()) ?? 0,
        );
      }).toList();

      summaries.add(MonthSummary(month: month, weeks: weekSummaries));
    }

    return summaries;
  }

  @override
  Future<void> updateMonthMeals({
    required String monthId,
    required int? mealCount,
  }) async {
    if (mealCount != null && mealCount < 1) {
      throw ArgumentError('mealCount must be at least 1');
    }
    await (_db.update(_db.months)..where((m) => m.id.equals(monthId))).write(
      MonthsCompanion(mealCount: Value(mealCount)),
    );
  }

  @override
  Future<void> reopenMonth(String monthId) async {
    await _db.transaction(() async {
      await (_db.update(_db.weeks)..where((w) => w.monthId.equals(monthId)))
          .write(
        const WeeksCompanion(
          closedAt: Value(null),
          monthId: Value(null),
        ),
      );
      await (_db.delete(_db.months)..where((m) => m.id.equals(monthId))).go();
    });
  }

  @override
  Future<void> deleteMonth(String monthId) async {
    await _db.transaction(() async {
      final weeksInMonth = await (_db.select(_db.weeks)
            ..where((w) => w.monthId.equals(monthId)))
          .get();
      final weekIds = weeksInMonth.map((w) => w.id).toList();
      if (weekIds.isNotEmpty) {
        await (_db.delete(_db.items)..where((i) => i.weekId.isIn(weekIds)))
            .go();
        await (_db.delete(_db.weeks)..where((w) => w.id.isIn(weekIds))).go();
      }
      await (_db.delete(_db.months)..where((m) => m.id.equals(monthId))).go();
    });
  }
}
