import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/providers/repository_providers.dart';
import 'package:expense_tracker/ui/history/history_screen.dart';
import 'package:expense_tracker/ui/history/month_detail_screen.dart';
import 'package:expense_tracker/ui/week_detail/week_detail_screen.dart';

import 'helpers/fake_grocery_repository.dart';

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

  testWidgets(
      'long press enters selection mode on History and shows combined total',
      (tester) async {
    final w1 = await repo.createWeek('Past 1');
    await repo.addItem(w1.id, 'Cheese', 400);
    await repo.closeWeek(w1.id);

    final w2 = await repo.createWeek('Past 2');
    await repo.addItem(w2.id, 'Juice', 350);
    await repo.closeWeek(w2.id);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Combined total: 4.00'), findsNothing);

    await tester.longPress(find.text('Past 1'));
    await tester.pumpAndSettle();

    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Combined total: 4.00'), findsOneWidget);

    await tester.tap(find.text('Past 2'));
    await tester.pumpAndSettle();

    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Combined total: 7.50'), findsOneWidget);

    await tester.tap(find.byTooltip('Cancel selection'));
    await tester.pumpAndSettle();

    expect(find.text('History'), findsOneWidget);
    expect(find.text('Combined total: 7.50'), findsNothing);
  });

  testWidgets('displays month cards first, then standalone closed weeks',
      (tester) async {
    final w1 = await repo.createWeek('Week 1');
    final w2 = await repo.createWeek('Week 2');
    await repo.addItem(w1.id, 'Apples', 1000);
    await repo.addItem(w2.id, 'Bananas', 2000);

    // Group into a month
    await repo.closeAsMonth(
      weekIds: [w1.id, w2.id],
      name: 'November 2026',
      mealCount: 15,
    );

    // Standalone closed week
    final w3 = await repo.createWeek('Standalone Closed');
    await repo.addItem(w3.id, 'Coffee', 500);
    await repo.closeWeek(w3.id);

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Months'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('2 weeks • 15 meals'), findsOneWidget);
    expect(find.text('30.00'), findsOneWidget);
    // 3000 total across 15 meals = 200 -> 2.00 / meal
    expect(find.text('2.00 / meal'), findsOneWidget);

    expect(find.text('Closed weeks'), findsOneWidget);
    expect(find.text('Standalone Closed'), findsOneWidget);
  });

  testWidgets('tapping month card opens MonthDetailScreen with actions',
      (tester) async {
    final w1 = await repo.createWeek('W1');
    await repo.addItem(w1.id, 'Milk', 1200);
    await repo.closeAsMonth(
      weekIds: [w1.id],
      name: 'October 2026',
      mealCount: 6,
    );

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('October 2026'));
    await tester.pumpAndSettle();

    expect(find.byType(MonthDetailScreen), findsOneWidget);
    expect(find.text('Total cost'), findsOneWidget);
    expect(find.text('12.00'), findsNWidgets(2));
    // 1200 / 6 = 200 -> 2.00 / meal
    expect(find.text('2.00 / meal'), findsOneWidget);
    expect(find.text('6 meals'), findsOneWidget);

    // Edit meals dialog
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Edit meals'), findsOneWidget);
    await tester.tap(find.text('Edit meals'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      '4',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // 1200 / 4 = 300 -> 3.00 / meal
    expect(find.text('3.00 / meal'), findsOneWidget);
    expect(find.text('4 meals'), findsOneWidget);

    // Clear meals
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Edit meals'), findsOneWidget);
    expect(find.text('Clear meals'), findsOneWidget);
    await tester.tap(find.text('Clear meals'));
    await tester.pumpAndSettle();

    expect(find.text('Per meal'), findsNothing);
    expect(find.text('4 meals'), findsNothing);

    // Menu now shows Set meals instead of Edit meals / Clear meals
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Set meals'), findsOneWidget);
    expect(find.text('Clear meals'), findsNothing);
  });

  testWidgets('month card without meals omits meals and per meal',
      (tester) async {
    final w1 = await repo.createWeek('W1');
    await repo.addItem(w1.id, 'Milk', 1200);
    await repo.closeAsMonth(
      weekIds: [w1.id],
      name: 'December 2026',
    );

    await tester.pumpWidget(createTestApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('1 week'), findsOneWidget);
    expect(find.text('12.00'), findsOneWidget);
    expect(find.textContaining('/ meal'), findsNothing);
  });
}
