import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/services/firestore_service.dart';

/// Opens the [TaskDetailSheet] for one task of a persisted pathway.
Future<void> showTaskDetailSheet(
  BuildContext context, {
  required PersistedPathway pathway,
  required Task task,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => TaskDetailSheet(pathway: pathway, task: task),
  );
}

/// Full task instructions with Complete / Skip, reminder editing, and an
/// adapt action. Changes persist through [roadmapProvider] unless the
/// optional callbacks are supplied (used by tests and previews).
class TaskDetailSheet extends ConsumerWidget {
  const TaskDetailSheet({
    super.key,
    required this.pathway,
    required this.task,
    this.onTaskChanged,
  });

  final PersistedPathway pathway;
  final Task task;

  /// When set, receives the updated task instead of persisting directly.
  final ValueChanged<Task>? onTaskChanged;

  Task _latestTask(WidgetRef ref) {
    final current = ref
        .watch(roadmapProvider)
        .pathwayById(pathway.id)
        ?.allTasks
        .where((t) => t.taskId == task.taskId)
        .firstOrNull;
    return current ?? task;
  }

  Future<void> _save(BuildContext context, WidgetRef ref, Task updated) async {
    final messenger = ScaffoldMessenger.of(context);
    if (onTaskChanged != null) {
      onTaskChanged!(updated);
      return;
    }
    try {
      await ref.read(roadmapProvider.notifier).updateTask(pathway.id, updated);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update task.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final current = _latestTask(ref);
    final reminder = current.customReminderTime ?? current.recommendedTime;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(current.title, style: textTheme.titleLarge),
                ),
                if (current.isCompleted)
                  Chip(
                    avatar: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Completed'),
                    visualDensity: VisualDensity.compact,
                  )
                else if (current.isSkipped)
                  const Chip(
                    avatar: Icon(Icons.skip_next_rounded, size: 16),
                    label: Text('Skipped'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                if (current.durationMinutes > 0)
                  _InfoChip(
                    icon: Icons.timer_outlined,
                    label: '${current.durationMinutes} min',
                  ),
                _InfoChip(icon: Icons.repeat_rounded, label: current.frequency),
                if (current.dayOfWeek.isNotEmpty)
                  _InfoChip(
                    icon: Icons.calendar_today_outlined,
                    label: current.dayOfWeek.join(', '),
                  ),
                if (reminder != null && reminder.isNotEmpty)
                  _InfoChip(icon: Icons.alarm_outlined, label: reminder),
                if (current.sets != null && current.repetitions != null)
                  _InfoChip(
                    icon: Icons.fitness_center_outlined,
                    label: '${current.sets} sets x ${current.repetitions}',
                  ),
              ],
            ),
            if (current.description.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Instructions',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                current.description.trim(),
                style: textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
            ],
            if (current.equipmentNeeded.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Equipment',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: current.equipmentNeeded
                    .map((item) => Chip(label: Text(item)))
                    .toList(),
              ),
            ],
            if (current.safetyNote != null &&
                current.safetyNote!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_outlined,
                      size: 20,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        current.safetyNote!.trim(),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            for (final tip in _tips(current)) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      tip,
                      style: textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.icon(
                  key: const Key('task_complete_button'),
                  onPressed: () => _save(
                    context,
                    ref,
                    current.copyWith(
                      isCompleted: !current.isCompleted,
                      isSkipped: false,
                      completedAt: !current.isCompleted
                          ? DateTime.now().toUtc()
                          : null,
                      clearCompletedAt: current.isCompleted,
                    ),
                  ),
                  icon: Icon(
                    current.isCompleted
                        ? Icons.undo_rounded
                        : Icons.check_rounded,
                  ),
                  label: Text(current.isCompleted ? 'Undo' : 'Complete'),
                ),
                OutlinedButton.icon(
                  key: const Key('task_skip_button'),
                  onPressed: () => _save(
                    context,
                    ref,
                    current.copyWith(
                      isSkipped: !current.isSkipped,
                      isCompleted: false,
                      clearCompletedAt: true,
                    ),
                  ),
                  icon: const Icon(Icons.skip_next_rounded),
                  label: Text(current.isSkipped ? 'Unskip' : 'Skip'),
                ),
                OutlinedButton.icon(
                  key: const Key('task_reminder_button'),
                  onPressed: () => _editReminder(context, ref, current),
                  icon: const Icon(Icons.alarm_outlined),
                  label: const Text('Edit Reminder Time'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton.icon(
              key: const Key('task_adapt_button'),
              onPressed: () => _adapt(context, ref, current),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Modify / Adapt Task'),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _tips(Task task) {
    return <String>[
      if (task.mainVariation != null && task.mainVariation!.trim().isNotEmpty)
        task.mainVariation!.trim(),
      if (task.easierVariation != null &&
          task.easierVariation!.trim().isNotEmpty)
        'Easier option: ${task.easierVariation!.trim()}',
      if (task.progressionTip != null && task.progressionTip!.trim().isNotEmpty)
        task.progressionTip!.trim(),
      if (task.restBetweenSets != null &&
          task.restBetweenSets!.trim().isNotEmpty)
        'Rest between sets: ${task.restBetweenSets!.trim()}',
    ];
  }

  Future<void> _editReminder(
    BuildContext context,
    WidgetRef ref,
    Task current,
  ) async {
    final initial = _parseTime(
      current.customReminderTime ?? current.recommendedTime,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial ?? const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null || !context.mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    await _save(context, ref, current.copyWith(customReminderTime: formatted));
  }

  TimeOfDay? _parseTime(String? raw) {
    if (raw == null) return null;
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), ''));
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  Future<void> _adapt(BuildContext context, WidgetRef ref, Task current) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modify / Adapt Task'),
        content: const Text(
          'Make this task fit your day without changing the whole pathway.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          if (current.easierVariation != null &&
              current.easierVariation!.trim().isNotEmpty)
            TextButton(
              key: const Key('task_adapt_easier'),
              onPressed: () => Navigator.of(context).pop('easier'),
              child: const Text('Use easier variation'),
            ),
          FilledButton(
            key: const Key('task_adapt_shorter'),
            onPressed: () => Navigator.of(context).pop('shorter'),
            child: const Text('Make it shorter'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;

    final updated = switch (choice) {
      'easier' => current.copyWith(
        description: current.easierVariation!.trim(),
      ),
      _ => current.copyWith(
        durationMinutes: current.durationMinutes > 2
            ? (current.durationMinutes / 2).ceil()
            : current.durationMinutes,
      ),
    };
    await _save(context, ref, updated);
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}
