import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/models/week_summary.dart';
import '../../utils/money.dart';
import '../history/history_screen.dart';
import '../week_detail/week_detail_screen.dart';
import 'open_weeks_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _showNewWeekDialog(BuildContext context, WidgetRef ref) {
    final defaultName = DateFormat('MMM d, yyyy').format(DateTime.now());
    final controller = TextEditingController(text: defaultName);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            final isValid = controller.text.trim().isNotEmpty;

            return AlertDialog(
              title: const Text('New Week'),
              content: TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Week Name',
                  hintText: 'e.g. Nov 23, 2026',
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: isValid
                    ? (value) {
                        Navigator.of(dialogContext).pop();
                        ref
                            .read(openWeeksProvider.notifier)
                            .createWeek(value.trim());
                      }
                    : null,
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isValid
                      ? () {
                          final name = controller.text.trim();
                          Navigator.of(dialogContext).pop();
                          ref
                              .read(openWeeksProvider.notifier)
                              .createWeek(name);
                        }
                      : null,
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openWeeksAsync = ref.watch(openWeeksProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Grocery Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'History',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: openWeeksAsync.when(
        data: (weeks) {
          if (weeks.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shopping_cart_outlined,
                    size: 64,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Start a new week',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _showNewWeekDialog(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('New week'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.read(openWeeksProvider.notifier).refresh(),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: weeks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final summary = weeks[index];
                return _WeekCard(summary: summary);
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Error: $err'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => ref.read(openWeeksProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showNewWeekDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New week'),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  final WeekSummary summary;

  const _WeekCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = summary.itemCount;
    final countText = '$count ${count == 1 ? 'item' : 'items'}';

    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => WeekDetailScreen(week: summary.week),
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
                      summary.week.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      countText,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatMoney(summary.total),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
