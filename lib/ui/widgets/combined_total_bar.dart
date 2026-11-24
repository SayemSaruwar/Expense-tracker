import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/totals_provider.dart';
import '../../utils/money.dart';

class CombinedTotalBar extends ConsumerWidget {
  final Set<String> selectedIds;
  final VoidCallback onClear;
  final VoidCallback? onCloseAsMonth;

  const CombinedTotalBar({
    super.key,
    required this.selectedIds,
    required this.onClear,
    this.onCloseAsMonth,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final key = makeWeekIdsKey(selectedIds);
    final totalAsync = ref.watch(combinedTotalProvider(key));

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant,
            width: 1.5,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${selectedIds.length} ${selectedIds.length == 1 ? 'week' : 'weeks'} selected',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  totalAsync.when(
                    data: (total) => Text(
                      'Combined total: ${formatMoney(total)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    loading: () => Text(
                      'Combined total: ...',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    error: (_, _) => Text(
                      'Combined total: 0.00',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onCloseAsMonth != null) ...[
              FilledButton.icon(
                icon: const Icon(Icons.calendar_month, size: 18),
                label: const Text('Close as month'),
                onPressed: onCloseAsMonth,
              ),
              const SizedBox(width: 4),
            ],
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Clear selection',
              onPressed: onClear,
            ),
          ],
        ),
      ),
    );
  }
}
