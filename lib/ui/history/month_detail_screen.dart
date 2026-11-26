import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/models/month_summary.dart';
import '../../utils/money.dart';
import '../week_detail/week_detail_screen.dart';
import 'month_provider.dart';

class MonthDetailScreen extends ConsumerWidget {
  final MonthSummary initialSummary;

  const MonthDetailScreen({
    super.key,
    required this.initialSummary,
  });

  void _showEditMealsDialog(
    BuildContext context,
    WidgetRef ref,
    MonthSummary summary,
  ) {
    final isSetting = summary.month.mealCount == null;
    final controller = TextEditingController(
      text: summary.month.mealCount?.toString() ?? '',
    );

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final meals = int.tryParse(controller.text.trim()) ?? 0;
            final isValid = meals >= 1;

            return AlertDialog(
              title: Text(isSetting ? 'Set meals' : 'Edit meals'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${isSetting ? 'Set' : 'Update'} the number of meals for ${summary.month.name}:',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Number of meals',
                      hintText: 'e.g. 60',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isValid
                      ? () async {
                          final count =
                              int.tryParse(controller.text.trim()) ?? meals;
                          Navigator.of(dialogContext).pop();
                          await ref
                              .read(monthSummariesProvider.notifier)
                              .updateMonthMeals(summary.month.id, count);
                        }
                      : null,
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmReopenMonth(
    BuildContext context,
    WidgetRef ref,
    MonthSummary summary,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reopen month?'),
        content: Text(
          'All weeks in "${summary.month.name}" will be moved back to open weeks and the month will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await ref
                  .read(monthSummariesProvider.notifier)
                  .reopenMonth(summary.month.id);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: const Text('Reopen month'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteMonth(
    BuildContext context,
    WidgetRef ref,
    MonthSummary summary,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete month?'),
        content: Text(
          'This will permanently delete "${summary.month.name}", all of its weeks, and all items in them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await ref
                  .read(monthSummariesProvider.notifier)
                  .deleteMonth(summary.month.id);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final months = ref.watch(monthSummariesProvider).value;
    final summary = months
            ?.where((m) => m.month.id == initialSummary.month.id)
            .firstOrNull ??
        initialSummary;

    final closedDateStr =
        DateFormat('MMM d, yyyy').format(summary.month.closedAt.toLocal());
    final mealCount = summary.month.mealCount;
    final perMeal = summary.perMeal;

    return Scaffold(
      appBar: AppBar(
        title: Text(summary.month.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'edit_meals') {
                _showEditMealsDialog(context, ref, summary);
              } else if (value == 'clear_meals') {
                await ref
                    .read(monthSummariesProvider.notifier)
                    .updateMonthMeals(summary.month.id, null);
              } else if (value == 'reopen') {
                _confirmReopenMonth(context, ref, summary);
              } else if (value == 'delete') {
                _confirmDeleteMonth(context, ref, summary);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'edit_meals',
                child: Row(
                  children: [
                    const Icon(Icons.restaurant_outlined),
                    const SizedBox(width: 8),
                    Text(mealCount == null ? 'Set meals' : 'Edit meals'),
                  ],
                ),
              ),
              if (mealCount != null)
                const PopupMenuItem(
                  value: 'clear_meals',
                  child: Row(
                    children: [
                      Icon(Icons.clear_all),
                      SizedBox(width: 8),
                      Text('Clear meals'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'reopen',
                child: Row(
                  children: [
                    Icon(Icons.unarchive_outlined),
                    SizedBox(width: 8),
                    Text('Reopen month'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: theme.colorScheme.error),
                    const SizedBox(width: 8),
                    Text(
                      'Delete month',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          Card.outlined(
            color: theme.colorScheme.surfaceContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Closed on $closedDateStr',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (mealCount != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$mealCount ${mealCount == 1 ? 'meal' : 'meals'}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total cost',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatMoney(summary.total),
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (perMeal != null) ...[
                        Container(
                          height: 40,
                          width: 1,
                          color: theme.colorScheme.outlineVariant,
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Per meal',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${formatMoney(perMeal)} / meal',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Weeks (${summary.weeks.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...summary.weeks.map(
            (w) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color:
                        theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => WeekDetailScreen(
                          week: w.week,
                          monthName: summary.month.name,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                w.week.name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${w.itemCount} ${w.itemCount == 1 ? 'item' : 'items'}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatMoney(w.total),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
