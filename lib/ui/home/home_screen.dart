import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/models/week_summary.dart';
import '../../utils/money.dart';
import '../history/history_screen.dart';
import '../week_detail/week_detail_screen.dart';
import '../widgets/combined_total_bar.dart';
import 'close_as_month_sheet.dart';
import 'open_weeks_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final Set<String> _selectedIds = {};

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  void _toggleSelection(String weekId) {
    setState(() {
      if (_selectedIds.contains(weekId)) {
        _selectedIds.remove(weekId);
      } else {
        _selectedIds.add(weekId);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
    });
  }

  Future<void> _showCloseAsMonthSheet(
    BuildContext context,
    List<WeekSummary> openWeeks,
  ) async {
    final selectedWeeks =
        openWeeks.where((w) => _selectedIds.contains(w.week.id)).toList();
    if (selectedWeeks.isEmpty) return;

    final total = selectedWeeks.fold<int>(0, (sum, w) => sum + w.total);

    final success = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => CloseAsMonthSheet(
        selectedWeeks: selectedWeeks,
        total: total,
        onConfirm: ({required name, required mealCount}) async {
          await ref.read(openWeeksProvider.notifier).closeAsMonth(
                weekIds: selectedWeeks.map((w) => w.week.id).toList(),
                name: name,
                mealCount: mealCount,
              );
        },
      ),
    );

    if (success == true && mounted) {
      _clearSelection();
    }
  }

  void _showNewWeekDialog(BuildContext context) {
    final defaultName = DateFormat('MMM d, yyyy').format(DateTime.now());
    final controller = TextEditingController(text: defaultName);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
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
                onChanged: (_) => setDialogState(() {}),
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
  Widget build(BuildContext context) {
    final openWeeksAsync = ref.watch(openWeeksProvider);

    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelectionMode) {
          _clearSelection();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _isSelectionMode
              ? IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Cancel selection',
                  onPressed: _clearSelection,
                )
              : null,
          title: Text(
            _isSelectionMode
                ? '${_selectedIds.length} selected'
                : 'Grocery Tracker',
          ),
          actions: [
            if (_isSelectionMode)
              openWeeksAsync.when(
                data: (weeks) => IconButton(
                  icon: const Icon(Icons.select_all),
                  tooltip: 'Select all',
                  onPressed: () {
                    setState(() {
                      if (_selectedIds.length == weeks.length) {
                        _selectedIds.clear();
                      } else {
                        _selectedIds.addAll(weeks.map((w) => w.week.id));
                      }
                    });
                  },
                ),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              )
            else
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
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => _showNewWeekDialog(context),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                itemCount: weeks.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final summary = weeks[index];
                  final isSelected = _selectedIds.contains(summary.week.id);

                  return _WeekCard(
                    summary: summary,
                    isSelectionMode: _isSelectionMode,
                    isSelected: isSelected,
                    onTap: () {
                      if (_isSelectionMode) {
                        _toggleSelection(summary.week.id);
                      } else {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                WeekDetailScreen(week: summary.week),
                          ),
                        );
                      }
                    },
                    onLongPress: () {
                      _toggleSelection(summary.week.id);
                    },
                  );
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
                  onPressed: () =>
                      ref.read(openWeeksProvider.notifier).refresh(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _isSelectionMode
            ? CombinedTotalBar(
                selectedIds: _selectedIds,
                onClear: _clearSelection,
                onCloseAsMonth: () {
                  final weeks = openWeeksAsync.value ?? [];
                  _showCloseAsMonthSheet(context, weeks);
                },
              )
            : null,
        floatingActionButton: _isSelectionMode
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _showNewWeekDialog(context),
                icon: const Icon(Icons.add),
                label: const Text('New week'),
              ),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  final WeekSummary summary;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _WeekCard({
    required this.summary,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = summary.itemCount;
    final countText = '$count ${count == 1 ? 'item' : 'items'}';

    return Card(
      elevation: isSelected ? 3 : 1,
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isSelected
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (isSelectionMode) ...[
                Icon(
                  isSelected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
                ),
                const SizedBox(width: 12),
              ],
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
