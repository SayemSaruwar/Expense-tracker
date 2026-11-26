import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

@DataClassName('MonthRow')
class Months extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get mealCount => integer().nullable()();
  DateTimeColumn get closedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('WeekRow')
class Weeks extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  DateTimeColumn get openedAt => dateTime()();
  DateTimeColumn get closedAt => dateTime().nullable()();
  TextColumn get monthId => text().nullable().references(Months, #id)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ItemRow')
class Items extends Table {
  TextColumn get id => text()();
  TextColumn get weekId => text().references(Weeks, #id)();
  TextColumn get name => text()();
  IntColumn get amount => integer()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Months, Weeks, Items])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(months);
            await m.addColumn(weeks, weeks.monthId);
          } else if (from < 3) {
            await m.alterTable(TableMigration(months));
          }
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'grocery_tracker',
      native: DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }
}
