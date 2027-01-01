import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/models/task.dart';
import 'package:flutter/material.dart';

enum TaskPreviewStatus { pending, completed, skipped }

/// A local task preview, not a mutation of the persisted roadmap.
class TaskPreview {
  const TaskPreview({required this.status, this.reminder});
  final TaskPreviewStatus status;
  final String? reminder;
}

class TaskDetailSheet extends StatefulWidget {
  const TaskDetailSheet({
    super.key,
    required this.task,
    required this.preview,
    required this.onChanged,
    this.onModify,
  });

  final Task task;
  final TaskPreview preview;
  final ValueChanged<TaskPreview> onChanged;
  final VoidCallback? onModify;

  @override
  State<TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<TaskDetailSheet> {
  late TaskPreview _preview = widget.preview;

  void _update(TaskPreview preview) {
    setState(() => _preview = preview);
    widget.onChanged(preview);
  }

  Future<void> _editReminder() async {
    final raw =
        _preview.reminder ??
        widget.task.customReminderTime ??
        widget.task.recommendedTime ??
        '';
    final parts = raw.split(':');
    final hour = parts.length == 2 ? int.tryParse(parts.first) : null;
    final minute = parts.length == 2 ? int.tryParse(parts.last) : null;
    final initial =
        hour != null &&
            minute != null &&
            hour >= 0 &&
            hour < 24 &&
            minute >= 0 &&
            minute < 60
        ? TimeOfDay(hour: hour, minute: minute)
        : TimeOfDay.now();
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (!mounted || picked == null) return;
    final reminder =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    _update(TaskPreview(status: _preview.status, reminder: reminder));
  }

  void _modify() {
    if (widget.onModify != null) {
      widget.onModify!();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modify / Adapt Task'),
        content: const Text(
          'Adaptive suggestions are coming soon. Your original task has not changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reminder =
        _preview.reminder ??
        task.customReminderTime ??
        task.recommendedTime ??
        'Anytime';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'YOUR ROUTINE',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.primary,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(task.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Chip(
                  avatar: const Icon(Icons.schedule, size: 16),
                  label: Text('${task.durationMinutes} min'),
                ),
                Chip(
                  avatar: const Icon(Icons.repeat, size: 16),
                  label: Text(task.frequency),
                ),
                if (_preview.status != TaskPreviewStatus.pending)
                  Chip(
                    label: Text(
                      _preview.status == TaskPreviewStatus.completed
                          ? 'Completed'
                          : 'Skipped',
                    ),
                  ),
              ],
            ),
            if (task.dayOfWeek.isNotEmpty)
              Text(
                task.dayOfWeek.join(' · '),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: AppSpacing.md),
            Text('Instructions', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              task.description.trim().isEmpty
                  ? 'No additional instructions.'
                  : task.description,
            ),
            if (task.sets != null ||
                task.repetitions != null ||
                task.holdDurationSeconds != null)
              Wrap(
                spacing: 10,
                children: [
                  if (task.sets != null) Text('${task.sets} sets'),
                  if (task.repetitions != null)
                    Text('${task.repetitions} reps'),
                  if (task.holdDurationSeconds != null)
                    Text('${task.holdDurationSeconds}s hold'),
                  if (task.restBetweenSets != null)
                    Text('Rest: ${task.restBetweenSets}'),
                ],
              ),
            const SizedBox(height: AppSpacing.md),
            Text('Equipment', style: theme.textTheme.titleMedium),
            if (task.equipmentNeeded.isEmpty)
              const Text('No equipment specified'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: task.equipmentNeeded
                  .map((item) => Chip(label: Text(item)))
                  .toList(),
            ),
            if (task.safetyNote?.trim().isNotEmpty ?? false)
              _Note(
                icon: Icons.health_and_safety_outlined,
                title: 'Safety note',
                text: task.safetyNote!,
                color: colors.tertiaryContainer,
              ),
            if (task.mainVariation?.trim().isNotEmpty ?? false)
              _Note(
                icon: Icons.swap_horiz,
                title: 'Variation',
                text: task.mainVariation!,
                color: colors.surfaceContainerHigh,
              ),
            if (task.easierVariation?.trim().isNotEmpty ?? false)
              _Note(
                icon: Icons.eco_outlined,
                title: 'Easier variation',
                text: task.easierVariation!,
                color: colors.surfaceContainerHigh,
              ),
            if (task.progressionTip?.trim().isNotEmpty ?? false)
              _Note(
                icon: Icons.trending_up,
                title: 'Progression tip',
                text: task.progressionTip!,
                color: colors.surfaceContainerHigh,
              ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              key: const Key('edit_task_reminder'),
              onPressed: _editReminder,
              icon: const Icon(Icons.alarm_outlined),
              label: Text('Edit Reminder Time · $reminder'),
            ),
            OutlinedButton.icon(
              onPressed: _modify,
              icon: const Icon(Icons.tune),
              label: const Text('Modify / Adapt Task'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Changes below are previewed for this session.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              key: const Key('complete_task_preview'),
              onPressed: () => _update(
                TaskPreview(
                  status: TaskPreviewStatus.completed,
                  reminder: _preview.reminder,
                ),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Complete'),
            ),
            TextButton(
              key: const Key('skip_task_preview'),
              onPressed: () => _update(
                TaskPreview(
                  status: TaskPreviewStatus.skipped,
                  reminder: _preview.reminder,
                ),
              ),
              child: const Text('Skip'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.icon,
    required this.title,
    required this.text,
    required this.color,
  });
  final IconData icon;
  final String title;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    child: Padding(
      padding: AppSpacing.cardPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                Text(text),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
