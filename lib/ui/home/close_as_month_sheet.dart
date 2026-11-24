import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../domain/models/week_summary.dart';
import '../../utils/money.dart';

class CloseAsMonthSheet extends StatefulWidget {
  final List<WeekSummary> selectedWeeks;
  final int total;
  final Future<void> Function({
    required String name,
    required int mealCount,
  }) onConfirm;

  const CloseAsMonthSheet({
    super.key,
    required this.selectedWeeks,
    required this.total,
    required this.onConfirm,
  });

  @override
  State<CloseAsMonthSheet> createState() => _CloseAsMonthSheetState();
}

class _CloseAsMonthSheetState extends State<CloseAsMonthSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _mealsController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final defaultName = DateFormat('MMMM yyyy').format(DateTime.now());
    _nameController = TextEditingController(text: defaultName);
    _mealsController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mealsController.dispose();
    super.dispose();
  }

  int get _mealCount => int.tryParse(_mealsController.text.trim()) ?? 0;

  int? get _perMeal {
    final meals = _mealCount;
    if (meals <= 0) return null;
    return (2 * widget.total + meals) ~/ (2 * meals);
  }

  bool get _isValid {
    return _nameController.text.trim().isNotEmpty && _mealCount >= 1;
  }

  Future<void> _submit() async {
    if (!_isValid || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      await widget.onConfirm(
        name: _nameController.text.trim(),
        mealCount: _mealCount,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to close as month: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perMeal = _perMeal;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Icon(
                    Icons.calendar_month,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Close as month',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Group ${widget.selectedWeeks.length} ${widget.selectedWeeks.length == 1 ? 'week' : 'weeks'} into a closed month with per-meal tracking.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Month name',
                  hintText: 'e.g. November 2026',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _mealsController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Number of meals',
                  hintText: 'e.g. 60',
                  border: const OutlineInputBorder(),
                  helperText: _mealCount <= 0
                      ? 'Enter meal count to compute per-meal cost'
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Card.outlined(
                color: theme.colorScheme.surfaceContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatMoney(widget.total),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        height: 36,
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
                                perMeal != null
                                    ? '${formatMoney(perMeal)} / meal'
                                    : '–',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: perMeal != null
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Included weeks',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: widget.selectedWeeks.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  itemBuilder: (context, index) {
                    final summary = widget.selectedWeeks[index];
                    return ListTile(
                      dense: true,
                      title: Text(
                        summary.week.name,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        '${summary.itemCount} ${summary.itemCount == 1 ? 'item' : 'items'}',
                      ),
                      trailing: Text(
                        formatMoney(summary.total),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _isValid && !_isSubmitting ? _submit : null,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: const Text('Confirm'),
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
