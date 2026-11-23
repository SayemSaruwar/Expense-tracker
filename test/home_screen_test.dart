import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/domain/grocery_repository.dart';
import 'package:expense_tracker/domain/models/item.dart';
import 'package:expense_tracker/domain/models/week.dart';
import 'package:expense_tracker/domain/models/week_summary.dart';
import 'package:expense_tracker/providers/repository_providers.dart';
import 'package:expense_tracker/ui/history/history_screen.dart';
import 'package:expense_tracker/ui/home/home_screen.dart';
import 'package:expense_tracker/ui/week_detail/week_detail_screen.dart';

class FakeGroceryRepository implements GroceryRepository {
  final List<Week> weeks = [];
  final List<Item> items = [];

  @override
  Future<List<WeekSummary>> getWeekSummaries({required bool open}) async {
    final filtered = weeks.where((w) => open ? w.isOpen : !w.isOpen).toList();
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
      weeks[index] = weeks[index].copyWith(closedAt: () => DateTime.now().toUtc());
    }
  }

  @override
  Future<void> reopenWeek(String weekId) async {
    final index = weeks.indexWhere((w) => w.id == weekId);
    if (index != -1) {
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
    return items
        .where((i) => weekIds.contains(i.weekId))
        .fold<int>(0, (sum, i) => sum + i.amount);
  }
}

Widget createTestApp(FakeGroceryRepository repo) {
  return ProviderScope(
    overrides: [
      groceryRepositoryProvider.overrideWithValue(repo),
    ],
    child: const MaterialApp(
      home: HomeScreen(),
    ),
  );
}

void main() {
  late FakeGroceryRepository repo;

  setUp(() {
    repo = FakeGroceryRepository();
  });

  testWidgets('displays empty state when there are no open weeks',
      (tester) async {
    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Start a new week'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('displays open weeks list with name, count, and total',
      (tester) async {
    final week = await repo.createWeek('Nov 23');
    await repo.addItem(week.id, 'Milk', 350);
    await repo.addItem(week.id, 'Eggs', 400);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Start a new week'), findsNothing);
    expect(find.text('Nov 23'), findsOneWidget);
    expect(find.text('2 items'), findsOneWidget);
    expect(find.text('7.50'), findsOneWidget);
  });

  testWidgets('creates a new week via dialog', (tester) async {
    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    // Tap FAB "+ New week"
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    // Dialog should be visible
    expect(find.text('New Week'), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);

    // Enter a new name
    await tester.enterText(find.byType(TextField), 'My Shopping Week');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // Dialog closed and new week card visible
    expect(find.text('My Shopping Week'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
  });

  testWidgets('navigates to History screen via AppBar action', (tester) async {
    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    final historyButton = find.byTooltip('History');
    expect(historyButton, findsOneWidget);

    await tester.tap(historyButton);
    await tester.pumpAndSettle();

    expect(find.byType(HistoryScreen), findsOneWidget);
  });

  testWidgets('tapping week card navigates to WeekDetailScreen',
      (tester) async {
    await repo.createWeek('Target Week');

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Target Week'));
    await tester.pumpAndSettle();

    expect(find.byType(WeekDetailScreen), findsOneWidget);
  });
}
