import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/domain/grocery_repository.dart';
import 'package:expense_tracker/domain/models/item.dart';
import 'package:expense_tracker/domain/models/week.dart';
import 'package:expense_tracker/domain/models/week_summary.dart';
import 'package:expense_tracker/providers/repository_providers.dart';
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

Widget createTestApp(FakeGroceryRepository repo, Week week) {
  return ProviderScope(
    overrides: [
      groceryRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      home: WeekDetailScreen(week: week),
    ),
  );
}

void main() {
  late FakeGroceryRepository repo;
  late Week testWeek;

  setUp(() async {
    repo = FakeGroceryRepository();
    testWeek = await repo.createWeek('Week 1');
  });

  testWidgets('displays table header, empty message, and pinned total row',
      (tester) async {
    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    expect(find.text('Week 1'), findsOneWidget);
    expect(find.text('Item'), findsOneWidget);
    expect(find.text('Amount'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('Add row'), findsOneWidget);
  });

  testWidgets('adds a new row and updates total', (tester) async {
    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add row'));
    await tester.pumpAndSettle();

    // Two text fields should appear: Item name and 0.00
    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));

    await tester.enterText(textFields.at(0), 'Apples');
    await tester.enterText(textFields.at(1), '4.50');

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('Apples'), findsOneWidget);
    expect(find.text('4.50'), findsNWidgets(2)); // Row amount + Total
  });

  testWidgets('validates empty name when adding row', (tester) async {
    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add row'));
    await tester.pumpAndSettle();

    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(1), '5.00');

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('Item name cannot be empty'), findsOneWidget);
    expect(repo.items, isEmpty);
  });

  testWidgets('validates invalid amount when adding row', (tester) async {
    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add row'));
    await tester.pumpAndSettle();

    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'Milk');
    await tester.enterText(textFields.at(1), 'abc');

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(repo.items, isEmpty);
  });

  testWidgets('tap cell to edit inline and update total', (tester) async {
    await repo.addItem(testWeek.id, 'Milk', 300);

    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('3.00'), findsNWidgets(2)); // row + total

    // Tap Item cell to edit inline
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();

    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));

    await tester.enterText(textFields.at(0), 'Oat Milk');
    await tester.enterText(textFields.at(1), '4.25');

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('Oat Milk'), findsOneWidget);
    expect(find.text('4.25'), findsNWidgets(2)); // row + total
    expect(repo.items.single.name, 'Oat Milk');
    expect(repo.items.single.amount, 425);
  });

  testWidgets('swipes row to delete with Undo snackbar', (tester) async {
    await repo.addItem(testWeek.id, 'Bread', 250);

    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('2.50'), findsNWidgets(2));

    // Swipe row to delete
    await tester.drag(find.text('Bread'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Bread'), findsNothing);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('Deleted "Bread"'), findsOneWidget);

    // Tap Undo
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('2.50'), findsNWidgets(2));
  });

  testWidgets('close week makes screen read-only and allows reopen',
      (tester) async {
    await repo.addItem(testWeek.id, 'Butter', 500);

    await tester.pumpWidget(createTestApp(repo, testWeek));
    await tester.pumpAndSettle();

    // Open menu and tap Close week
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Close week'));
    await tester.pumpAndSettle();

    // Confirm close in dialog
    expect(find.text('Close week?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Close week'));
    await tester.pumpAndSettle();

    // Screen should now be closed / read-only
    expect(find.text('Closed (Read-only)'), findsOneWidget);
    expect(find.text('Add row'), findsNothing);

    // Open menu again - should show Reopen and Delete
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();

    expect(find.text('Reopen'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    // Tap Reopen
    await tester.tap(find.text('Reopen'));
    await tester.pumpAndSettle();

    // Back to open state
    expect(find.text('Closed (Read-only)'), findsNothing);
    expect(find.text('Add row'), findsOneWidget);
  });
}
