import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/domain/grocery_repository.dart';
import 'package:expense_tracker/domain/models/item.dart';
import 'package:expense_tracker/domain/models/week.dart';
import 'package:expense_tracker/domain/models/week_summary.dart';
import 'package:expense_tracker/providers/repository_providers.dart';
import 'package:expense_tracker/ui/history/history_screen.dart';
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
      home: HistoryScreen(),
    ),
  );
}

void main() {
  late FakeGroceryRepository repo;

  setUp(() {
    repo = FakeGroceryRepository();
  });

  testWidgets('displays empty state when there are no closed weeks',
      (tester) async {
    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('No closed weeks yet'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('displays closed week card with name, count, and total',
      (tester) async {
    final week = await repo.createWeek('Past Week');
    await repo.addItem(week.id, 'Apples', 600);
    await repo.closeWeek(week.id);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('No closed weeks yet'), findsNothing);
    expect(find.text('Past Week'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('6.00'), findsOneWidget);
  });

  testWidgets('reopens a closed week via card menu', (tester) async {
    final week = await repo.createWeek('Closed Week');
    await repo.closeWeek(week.id);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Closed Week'), findsOneWidget);

    // Open card popup menu
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();

    expect(find.text('Reopen'), findsOneWidget);
    await tester.tap(find.text('Reopen'));
    await tester.pumpAndSettle();

    // Week is reopened, so it disappears from History
    expect(find.text('Closed Week'), findsNothing);
    expect(find.text('No closed weeks yet'), findsOneWidget);
    expect(repo.weeks.single.isOpen, isTrue);
  });

  testWidgets('deletes a closed week via card menu with confirmation',
      (tester) async {
    final week = await repo.createWeek('To Delete');
    await repo.addItem(week.id, 'Milk', 300);
    await repo.closeWeek(week.id);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    // Open card popup menu
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    // Confirmation dialog
    expect(find.text('Delete week?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('To Delete'), findsNothing);
    expect(find.text('No closed weeks yet'), findsOneWidget);
    expect(repo.weeks, isEmpty);
    expect(repo.items, isEmpty);
  });

  testWidgets('tapping card opens WeekDetailScreen in read-only mode',
      (tester) async {
    final week = await repo.createWeek('Read-Only Week');
    await repo.closeWeek(week.id);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Read-Only Week'));
    await tester.pumpAndSettle();

    expect(find.byType(WeekDetailScreen), findsOneWidget);
    expect(find.text('Closed (Read-only)'), findsOneWidget);
    expect(find.text('Add row'), findsNothing);
  });
}
