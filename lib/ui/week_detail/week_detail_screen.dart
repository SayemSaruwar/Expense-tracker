import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/item.dart';
import '../../domain/models/week.dart';
import '../../utils/money.dart';
import 'week_detail_provider.dart';

class WeekDetailScreen extends ConsumerStatefulWidget {
  final Week week;
  final String? monthName;

  const WeekDetailScreen({
    super.key,
    required this.week,
    this.monthName,
  });

  @override
  ConsumerState<WeekDetailScreen> createState() => _WeekDetailScreenState();
}

class _WeekDetailScreenState extends ConsumerState<WeekDetailScreen> {
  late Week _currentWeek;
  final Set<String> _dismissedItemIds = {};

  bool _isAddingRow = false;
  final _addNameController = TextEditingController();
  final _addAmountController = TextEditingController();
  final _addNameFocusNode = FocusNode();
  final _addAmountFocusNode = FocusNode();

  String? _editingItemId;
  final _editNameController = TextEditingController();
  final _editAmountController = TextEditingController();
  final _editNameFocusNode = FocusNode();
  final _editAmountFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _currentWeek = widget.week;
  }

  @override
  void dispose() {
    _addNameController.dispose();
    _addAmountController.dispose();
    _addNameFocusNode.dispose();
    _addAmountFocusNode.dispose();

    _editNameController.dispose();
    _editAmountController.dispose();
    _editNameFocusNode.dispose();
    _editAmountFocusNode.dispose();
    super.dispose();
  }

  void _startAddingRow() {
    setState(() {
      _isAddingRow = true;
      _editingItemId = null;
      _addNameController.clear();
      _addAmountController.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _addNameFocusNode.requestFocus();
    });
  }

  void _cancelAddingRow() {
    setState(() {
      _isAddingRow = false;
      _addNameController.clear();
      _addAmountController.clear();
    });
  }

  Future<void> _saveNewRow() async {
    final name = _addNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item name cannot be empty')),
      );
      _addNameFocusNode.requestFocus();
      return;
    }

    final amount = parseMoney(_addAmountController.text);
    if (amount == null || amount < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount')),
      );
      _addAmountFocusNode.requestFocus();
      return;
    }

    await ref
        .read(weekDetailControllerProvider)
        .addItem(_currentWeek.id, name, amount);

    setState(() {
      _isAddingRow = false;
      _addNameController.clear();
      _addAmountController.clear();
    });
  }

  void _startEditingItem(Item item, {required bool focusAmount}) {
    setState(() {
      _isAddingRow = false;
      _editingItemId = item.id;
      _editNameController.text = item.name;
      _editAmountController.text = formatMoney(item.amount);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (focusAmount) {
        _editAmountFocusNode.requestFocus();
      } else {
        _editNameFocusNode.requestFocus();
      }
    });
  }

  void _cancelEditingItem() {
    setState(() {
      _editingItemId = null;
      _editNameController.clear();
      _editAmountController.clear();
    });
  }

  Future<void> _saveEditedItem(Item item) async {
    final name = _editNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item name cannot be empty')),
      );
      _editNameFocusNode.requestFocus();
      return;
    }

    final amount = parseMoney(_editAmountController.text);
    if (amount == null || amount < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount')),
      );
      _editAmountFocusNode.requestFocus();
      return;
    }

    await ref.read(weekDetailControllerProvider).updateItem(
          _currentWeek.id,
          item.copyWith(name: name, amount: amount),
        );

    setState(() {
      _editingItemId = null;
      _editNameController.clear();
      _editAmountController.clear();
    });
  }

  void _confirmCloseWeek() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Close week?'),
        content: const Text(
          'This week will be moved to History. You can reopen it at any time.',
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
                  .read(weekDetailControllerProvider)
                  .closeWeek(_currentWeek.id);
              if (mounted) {
                setState(() {
                  _currentWeek = _currentWeek.copyWith(
                    closedAt: () => DateTime.now().toUtc(),
                  );
                });
              }
            },
            child: const Text('Close week'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteWeek() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete week?'),
        content: const Text(
          'This will permanently delete this week and all of its items.',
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
                  .read(weekDetailControllerProvider)
                  .deleteWeek(_currentWeek.id);
              if (mounted) {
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
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(weekItemsProvider(_currentWeek.id));
    final theme = Theme.of(context);
    final isOpen = _currentWeek.isOpen;

    return Scaffold(
      appBar: AppBar(
        title: Text(_currentWeek.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'close') {
                _confirmCloseWeek();
              } else if (value == 'reopen') {
                await ref
                    .read(weekDetailControllerProvider)
                    .reopenWeek(_currentWeek.id);
                if (mounted) {
                  setState(() {
                    _currentWeek = _currentWeek.copyWith(closedAt: () => null);
                  });
                }
              } else if (value == 'delete') {
                _confirmDeleteWeek();
              }
            },
            itemBuilder: (context) => [
              if (isOpen)
                const PopupMenuItem(
                  value: 'close',
                  child: Row(
                    children: [
                      Icon(Icons.archive_outlined),
                      SizedBox(width: 8),
                      Text('Close week'),
                    ],
                  ),
                )
              else ...[
                if (!_currentWeek.belongsToMonth && widget.monthName == null)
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
                      Icon(Icons.delete_outline, color: theme.colorScheme.error),
                      const SizedBox(width: 8),
                      Text(
                        'Delete',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (rawItems) {
          final items = rawItems
              .where((i) => !_dismissedItemIds.contains(i.id))
              .toList();
          final total = items.fold<int>(0, (sum, i) => sum + i.amount);

          final isGroupedInMonth =
              _currentWeek.belongsToMonth || widget.monthName != null;

          return Column(
            children: [
              if (!isOpen)
                Container(
                  width: double.infinity,
                  color: theme.colorScheme.surfaceContainerHighest,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        isGroupedInMonth
                            ? Icons.calendar_month
                            : Icons.lock_outline,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isGroupedInMonth
                            ? 'Part of ${widget.monthName ?? 'a month'}'
                            : 'Closed (Read-only)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              // Table Header
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Item',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: Text(
                        'Amount',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Table Body
              Expanded(
                child: items.isEmpty && !_isAddingRow
                    ? Center(
                        child: Text(
                          isOpen
                              ? 'No items yet. Tap "+ Add row" below.'
                              : 'No items.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: items.length + (_isAddingRow ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index < items.length) {
                            final item = items[index];
                            final isEditing = item.id == _editingItemId;

                            if (isEditing) {
                              return _buildEditingRow(item, theme);
                            }

                            final rowWidget =
                                _buildItemRow(item, theme, isOpen);

                            if (!isOpen) {
                              return rowWidget;
                            }

                            return Dismissible(
                              key: ValueKey(item.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                color: theme.colorScheme.error,
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 16),
                                child: Icon(
                                  Icons.delete_outline,
                                  color: theme.colorScheme.onError,
                                ),
                              ),
                              onDismissed: (_) {
                                setState(() {
                                  _dismissedItemIds.add(item.id);
                                });
                                ref
                                    .read(weekDetailControllerProvider)
                                    .deleteItem(_currentWeek.id, item.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Deleted "${item.name}"'),
                                    action: SnackBarAction(
                                      label: 'Undo',
                                      onPressed: () {
                                        setState(() {
                                          _dismissedItemIds.remove(item.id);
                                        });
                                        ref
                                            .read(weekDetailControllerProvider)
                                            .restoreItem(_currentWeek.id, item);
                                      },
                                    ),
                                  ),
                                );
                              },
                              child: rowWidget,
                            );
                          } else {
                            return _buildDraftRow(theme);
                          }
                        },
                      ),
              ),
              // Action Button
              if (isOpen && !_isAddingRow)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _startAddingRow,
                      icon: const Icon(Icons.add),
                      label: const Text('Add row'),
                    ),
                  ),
                ),
              // Pinned Total Row
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  border: Border(
                    top: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                      width: 1.5,
                    ),
                  ),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  children: [
                    Text(
                      'Total',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatMoney(total),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildItemRow(Item item, ThemeData theme, bool isOpen) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: isOpen
                  ? () => _startEditingItem(item, focusAmount: false)
                  : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Text(
                  item.name,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 120,
            child: InkWell(
              onTap: isOpen
                  ? () => _startEditingItem(item, focusAmount: true)
                  : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Text(
                  formatMoney(item.amount),
                  textAlign: TextAlign.right,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditingRow(Item item, ThemeData theme) {
    return Container(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _editNameController,
              focusNode: _editNameFocusNode,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Item name',
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _editAmountFocusNode.requestFocus(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 100,
            child: TextField(
              controller: _editAmountController,
              focusNode: _editAmountFocusNode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                isDense: true,
                hintText: '0.00',
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _saveEditedItem(item),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.check, color: Colors.green),
            tooltip: 'Save',
            onPressed: () => _saveEditedItem(item),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel',
            onPressed: _cancelEditingItem,
          ),
        ],
      ),
    );
  }

  Widget _buildDraftRow(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _addNameController,
              focusNode: _addNameFocusNode,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Item name',
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _addAmountFocusNode.requestFocus(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 100,
            child: TextField(
              controller: _addAmountController,
              focusNode: _addAmountFocusNode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                isDense: true,
                hintText: '0.00',
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _saveNewRow(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.check, color: Colors.green),
            tooltip: 'Add',
            onPressed: _saveNewRow,
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel',
            onPressed: _cancelAddingRow,
          ),
        ],
      ),
    );
  }
}
