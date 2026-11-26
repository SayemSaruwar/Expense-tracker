import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/month_summary.dart';
import '../../domain/models/week_summary.dart';
import '../../utils/money.dart';
import '../week_detail/week_detail_screen.dart';
import '../widgets/combined_total_bar.dart';
import 'history_provider.dart';
import 'month_detail_screen.dart';
import 'month_provider.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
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

  void _confirmDeleteWeek(WeekSummary summary) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete week?'),
        content: Text(
          'This will permanently delete "${summary.week.name}" and all of its items.',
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
                  .read(historyWeeksProvider.notifier)
                  .deleteWeek(summary.week.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(historyWeeksProvider);
    final monthsAsync = ref.watch(monthSummariesProvider);
    final theme = Theme.of(context);

    final isLoading = historyAsync.isLoading || monthsAsync.isLoading;
    final hasError = historyAsync.hasError || monthsAsync.hasError;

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
                : 'History',
          ),
          actions: [
            if (_isSelectionMode)
              historyAsync.when(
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
              ),
          ],
        ),
        body: isLoading && !historyAsync.hasValue && !monthsAsync.hasValue
            ? const Center(child: CircularProgressIndicator())
            : hasError
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Error: ${historyAsync.error ?? monthsAsync.error}',
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () {
                            ref.read(historyWeeksProvider.notifier).refresh();
                            ref.read(monthSummariesProvider.notifier).refresh();
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : _buildContent(
                    context,
                    theme,
                    monthsAsync.value ?? [],
                    historyAsync.value ?? [],
                  ),
        bottomNavigationBar: _isSelectionMode
            ? CombinedTotalBar(
                selectedIds: _selectedIds,
                onClear: _clearSelection,
              )
            : null,
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ThemeData theme,
    List<MonthSummary> months,
    List<WeekSummary> standaloneWeeks,
  ) {
    if (months.isEmpty && standaloneWeeks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 64,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'No closed weeks yet',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Weeks you close will appear here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.read(historyWeeksProvider.notifier).refresh(),
          ref.read(monthSummariesProvider.notifier).refresh(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          if (months.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Months',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            ...months.map(
              (m) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MonthCard(
                  summary: m,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MonthDetailScreen(initialSummary: m),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          if (standaloneWeeks.isNotEmpty) ...[
            if (months.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Text(
                  'Closed weeks',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ...standaloneWeeks.map((summary) {
              final isSelected = _selectedIds.contains(summary.week.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _HistoryWeekCard(
                  summary: summary,
                  isSelectionMode: _isSelectionMode,
                  isSelected: isSelected,
                  onTap: () async {
                    if (_isSelectionMode) {
                      _toggleSelection(summary.week.id);
                    } else {
                      await Navigator.of(context).push(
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
                  onReopen: () async {
                    await ref
                        .read(historyWeeksProvider.notifier)
                        .reopenWeek(summary.week.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Reopened "${summary.week.name}"'),
                        ),
                      );
                    }
                  },
                  onDelete: () => _confirmDeleteWeek(summary),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  final MonthSummary summary;
  final VoidCallback onTap;

  const _MonthCard({
    required this.summary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perMeal = summary.perMeal;
    final weekCount = summary.weeks.length;
    final weekCountText = '$weekCount ${weekCount == 1 ? 'week' : 'weeks'}';
    final mealCount = summary.month.mealCount;
    final mealCountText = mealCount != null
        ? '$mealCount ${mealCount == 1 ? 'meal' : 'meals'}'
        : null;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.calendar_month,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      summary.month.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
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
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    mealCountText != null
                        ? '$weekCountText • $mealCountText'
                        : weekCountText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (perMeal != null)
                    Text(
                      '${formatMoney(perMeal)} / meal',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryWeekCard extends StatelessWidget {
  final WeekSummary summary;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onReopen;
  final VoidCallback onDelete;

  const _HistoryWeekCard({
    required this.summary,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.onReopen,
    required this.onDelete,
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            summary.week.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Closed',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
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
              if (!isSelectionMode) ...[
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'reopen') {
                      onReopen();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'reopen',
                      child: Row(
                        children: [
                          Icon(Icons.unarchive_outlined),
                          SizedBox(width: 8),
                          Text('Reopen'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Delete',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
