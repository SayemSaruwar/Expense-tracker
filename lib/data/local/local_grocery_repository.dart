import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/grocery_repository.dart';
import '../../domain/models/item.dart';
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
        i.amount.sum(),
        i.id.count(),
      ])
      ..join([
        leftOuterJoin(i, i.weekId.equalsExp(w.id)),
      ]);

    if (open) {
      query.where(w.closedAt.isNull());
    } else {
      query.where(w.closedAt.isNotNull());
    }

    query
      ..groupBy([w.id, w.name, w.openedAt, w.closedAt])
      ..orderBy([OrderingTerm.desc(w.openedAt)]);

    final rows = await query.get();

    return rows.map((row) {
      final week = Week(
        id: row.read(w.id)!,
        name: row.read(w.name)!,
        openedAt: row.read(w.openedAt)!.toUtc(),
        closedAt: row.read(w.closedAt)?.toUtc(),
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
}
