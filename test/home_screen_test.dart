import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/providers/repository_providers.dart';
import 'package:expense_tracker/ui/history/history_screen.dart';
import 'package:expense_tracker/ui/home/home_screen.dart';
import 'package:expense_tracker/ui/week_detail/week_detail_screen.dart';

import 'helpers/fake_grocery_repository.dart';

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

  testWidgets('long press enters selection mode and shows combined total bar',
      (tester) async {
    final w1 = await repo.createWeek('Week 1');
    await repo.addItem(w1.id, 'Apples', 500);
    final w2 = await repo.createWeek('Week 2');
    await repo.addItem(w2.id, 'Bread', 300);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Combined total: 5.00'), findsNothing);

    await tester.longPress(find.text('Week 1'));
    await tester.pumpAndSettle();

    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Combined total: 5.00'), findsOneWidget);

    await tester.tap(find.text('Week 2'));
    await tester.pumpAndSettle();

    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Combined total: 8.00'), findsOneWidget);

    await tester.tap(find.byTooltip('Cancel selection'));
    await tester.pumpAndSettle();

    expect(find.text('Grocery Tracker'), findsOneWidget);
    expect(find.text('Combined total: 8.00'), findsNothing);
  });

  testWidgets('Close as month bottom sheet groups selected weeks and exits selection',
      (tester) async {
    final w1 = await repo.createWeek('Week 1');
    final w2 = await repo.createWeek('Week 2');
    await repo.addItem(w1.id, 'Milk', 500);
    await repo.addItem(w2.id, 'Bread', 300);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Week 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week 2'));
    await tester.pumpAndSettle();

    expect(find.text('Close as month'), findsOneWidget);
    await tester.tap(find.text('Close as month'));
    await tester.pumpAndSettle();

    expect(find.text('Included weeks'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('8.00'), findsWidgets);
    expect(find.text('Per meal'), findsNothing);

    // Confirm is enabled when meals is blank (optional)
    final confirmWhenBlank = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm'),
    );
    expect(confirmWhenBlank.onPressed, isNotNull);

    // Entering 0 shows field error and disables confirm
    await tester.enterText(
      find.widgetWithText(TextField, 'Meals (optional)'),
      '0',
    );
    await tester.pumpAndSettle();

    expect(find.text('Enter at least 1 meal'), findsOneWidget);
    final confirmWhenZero = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm'),
    );
    expect(confirmWhenZero.onPressed, isNull);

    // Enter meal count 4
    await tester.enterText(
      find.widgetWithText(TextField, 'Meals (optional)'),
      '4',
    );
    await tester.pumpAndSettle();

    // 8.00 total across 4 meals = 2.00 / meal
    expect(find.text('Per meal'), findsOneWidget);
    expect(find.text('2.00 / meal'), findsOneWidget);

    final confirmButtonActive = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm'),
    );
    expect(confirmButtonActive.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    // Weeks are now closed as month, so home is empty and selection mode exited
    expect(find.text('Start a new week'), findsOneWidget);
    expect(repo.months.length, equals(1));
    expect(repo.months.first.mealCount, equals(4));
    expect(repo.weeks.every((w) => !w.isOpen && w.belongsToMonth), isTrue);
  });

  testWidgets('Close as month works with blank meals (optional)',
      (tester) async {
    final w1 = await repo.createWeek('Week 1');
    await repo.addItem(w1.id, 'Milk', 500);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Week 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close as month'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(repo.months.length, equals(1));
    expect(repo.months.first.mealCount, isNull);
  });
}
