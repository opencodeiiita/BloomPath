import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/dashboard/dashboard_provider.dart';

/// Result returned when the user saves changes in [showModifyTaskDialog].
@immutable
class ModifiedTaskDraft {
  const ModifiedTaskDraft({required this.title, required this.durationMinutes});

  final String title;
  final int durationMinutes;
}

/// Opens a calm dialog allowing local task customization for today's checklist
/// while clearly indicating that persistent AI adaptation/cloud sync is upcoming.
Future<ModifiedTaskDraft?> showModifyTaskDialog(
  BuildContext context, {
  required DashboardTaskItem item,
}) {
  return showDialog<ModifiedTaskDraft>(
    context: context,
    builder: (dialogContext) => _ModifyTaskDialog(item: item),
  );
}

class _ModifyTaskDialog extends StatefulWidget {
  const _ModifyTaskDialog({required this.item});

  final DashboardTaskItem item;

  @override
  State<_ModifyTaskDialog> createState() => _ModifyTaskDialogState();
}

class _ModifyTaskDialogState extends State<_ModifyTaskDialog> {
  late final TextEditingController _titleController;
  late int _durationMinutes;
  String? _errorText;

  static const List<int> _durationPresets = <int>[5, 10, 15, 20, 30];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.item.title);
    _durationMinutes = widget.item.durationMinutes > 0
        ? widget.item.durationMinutes
        : 10;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _titleController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'Enter a task title.');
      return;
    }
    Navigator.of(
      context,
    ).pop(ModifiedTaskDraft(title: trimmed, durationMinutes: _durationMinutes));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final easierTip = widget.item.task.easierVariation?.trim();

    return AlertDialog(
      title: const Text('Modify Task'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Adjust this habit for today\'s schedule. Changes stay on this dashboard preview; AI task adaptation and cloud sync will arrive in a follow-up update.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (easierTip != null && easierTip.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm + 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm + 2),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Text(
                  'Easier option: $easierTip',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('modify_task_title_input'),
              controller: _titleController,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Task title',
                errorText: _errorText,
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Duration', style: textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs + 2),
            Wrap(
              spacing: AppSpacing.xs + 2,
              runSpacing: AppSpacing.xs,
              children: _durationPresets.map((minutes) {
                return ChoiceChip(
                  label: Text('$minutes min'),
                  selected: _durationMinutes == minutes,
                  onSelected: (_) {
                    setState(() => _durationMinutes = minutes);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('modify_task_save_button'),
          onPressed: _submit,
          child: const Text('Save Changes'),
        ),
      ],
    );
  }
}

/// Opens a clean dialog to adjust a task's reminder label for today's checklist
/// while clarifying that scheduled notification sync is coming in a follow-up.
Future<String?> showEditReminderDialog(
  BuildContext context, {
  required DashboardTaskItem item,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _EditReminderDialog(item: item),
  );
}

class _EditReminderDialog extends StatefulWidget {
  const _EditReminderDialog({required this.item});

  final DashboardTaskItem item;

  @override
  State<_EditReminderDialog> createState() => _EditReminderDialogState();
}

class _EditReminderDialogState extends State<_EditReminderDialog> {
  static const List<String> _presets = <String>[
    '07:30',
    '12:30',
    '18:00',
    '21:30',
  ];

  late String _selectedTime;

  @override
  void initState() {
    super.initState();
    _selectedTime = widget.item.reminderTime;
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null || !mounted) return;

    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() {
      _selectedTime = formatReminderLabel('$hh:$mm');
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return AlertDialog(
      title: const Text('Edit Reminder'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose a preferred reminder cue for "${widget.item.title}". Updates appear on today\'s card; background notification scheduling will connect in a follow-up update.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Selected: $_selectedTime',
              style: textTheme.titleSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs + 2,
              runSpacing: AppSpacing.xs,
              children: _presets.map((raw) {
                final label = formatReminderLabel(raw);
                return ChoiceChip(
                  label: Text(label),
                  selected: _selectedTime == label,
                  onSelected: (_) {
                    setState(() => _selectedTime = label);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _pickCustomTime,
              icon: const Icon(Icons.access_time_rounded, size: 18),
              label: const Text('Pick Custom Time'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('edit_reminder_save_button'),
          onPressed: () => Navigator.of(context).pop(_selectedTime),
          child: const Text('Save Reminder'),
        ),
      ],
    );
  }
}
