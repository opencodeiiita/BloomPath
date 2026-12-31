import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/roadmap/task_detail_sheet.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/services/firestore_service.dart';

/// Full detail for one persisted pathway: progress ring, status toggle,
/// safety notes, weekly milestones, and a phase timeline whose tasks open
/// [TaskDetailSheet]. [highlightTaskId] deep-links to one task: it is
/// scrolled into view and outlined.
class RoadmapDetailScreen extends ConsumerStatefulWidget {
  const RoadmapDetailScreen({
    super.key,
    required this.pathwayId,
    this.pathway,
    this.highlightTaskId,
  });

  final String pathwayId;

  /// Optional snapshot used until provider state catches up (and in tests).
  final PersistedPathway? pathway;
  final String? highlightTaskId;

  @override
  ConsumerState<RoadmapDetailScreen> createState() =>
      _RoadmapDetailScreenState();
}

class _RoadmapDetailScreenState extends ConsumerState<RoadmapDetailScreen> {
  final GlobalKey _highlightKey = GlobalKey();
  bool _scrolledToHighlight = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(roadmapProvider);
    final pathway = state.pathwayById(widget.pathwayId) ?? widget.pathway;

    if (pathway == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pathway')),
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator()
              : const Padding(
                  padding: AppSpacing.screenPadding,
                  child: Text(
                    'This pathway could not be found. It may have been '
                    'deleted.',
                    textAlign: TextAlign.center,
                  ),
                ),
        ),
      );
    }

    if (widget.highlightTaskId != null && !_scrolledToHighlight) {
      _scrolledToHighlight = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final highlightContext = _highlightKey.currentContext;
        if (highlightContext != null) {
          Scrollable.ensureVisible(
            highlightContext,
            duration: const Duration(milliseconds: 350),
            alignment: 0.2,
          );
        }
      });
    }

    final theme = Theme.of(context);
    final roadmap = pathway.roadmap;
    final percent = (pathway.progress * 100).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Pathway Details')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          Text(roadmap.title, style: theme.textTheme.headlineSmall),
          if (roadmap.description.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              roadmap.description.trim(),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: AppSpacing.cardPadding,
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          key: const Key('roadmap_progress_ring'),
                          value: pathway.progress,
                          strokeWidth: 8,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHigh,
                        ),
                        Center(
                          child: Text(
                            '$percent%',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${pathway.completedTaskCount} of '
                          '${pathway.taskCount} tasks done',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${roadmap.estimatedDurationWeeks} week plan · '
                          '${roadmap.phases.length} phases',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _StatusToggle(pathway: pathway),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (roadmap.safetyDisclaimer.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _SafetyNotesCard(text: roadmap.safetyDisclaimer.trim()),
          ],
          if (roadmap.milestones.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Weekly milestones',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final milestone in roadmap.milestones)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  milestone.isAchieved
                      ? Icons.flag_rounded
                      : Icons.flag_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text('Week ${milestone.weekNumber}: ${milestone.title}'),
                subtitle: milestone.goal == null || milestone.goal!.isEmpty
                    ? null
                    : Text(milestone.goal!),
                trailing: milestone.rewardBadge.isEmpty
                    ? null
                    : Chip(
                        label: Text(milestone.rewardBadge),
                        visualDensity: VisualDensity.compact,
                      ),
              ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Timeline',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < roadmap.phases.length; i++)
            _PhaseTimelineItem(
              pathway: pathway,
              phaseIndex: i,
              isLast: i == roadmap.phases.length - 1,
              highlightTaskId: widget.highlightTaskId,
              highlightKey: _highlightKey,
            ),
        ],
      ),
    );
  }
}

class _StatusToggle extends ConsumerWidget {
  const _StatusToggle({required this.pathway});

  final PersistedPathway pathway;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBusy = ref.watch(roadmapProvider).isMutating;
    final canToggle =
        pathway.status == PathwayStatus.active ||
        pathway.status == PathwayStatus.paused;

    if (!canToggle) {
      return Chip(
        avatar: const Icon(Icons.info_outline_rounded, size: 16),
        label: Text(_statusLabel(pathway.status)),
        visualDensity: VisualDensity.compact,
      );
    }

    return SegmentedButton<PathwayStatus>(
      key: const Key('roadmap_status_toggle'),
      segments: const [
        ButtonSegment(
          value: PathwayStatus.active,
          icon: Icon(Icons.play_arrow_rounded, size: 16),
          label: Text('Active'),
        ),
        ButtonSegment(
          value: PathwayStatus.paused,
          icon: Icon(Icons.pause_rounded, size: 16),
          label: Text('Paused'),
        ),
      ],
      selected: {pathway.status},
      showSelectedIcon: false,
      onSelectionChanged: isBusy
          ? null
          : (selection) async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await ref
                    .read(roadmapProvider.notifier)
                    .setPathwayStatus(pathway.id, selection.first);
              } catch (_) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Could not update pathway status.'),
                  ),
                );
              }
            },
    );
  }

  static String _statusLabel(PathwayStatus status) => switch (status) {
    PathwayStatus.active => 'Active',
    PathwayStatus.paused => 'Paused',
    PathwayStatus.archived => 'Archived',
    PathwayStatus.completed => 'Completed',
  };
}

class _SafetyNotesCard extends StatelessWidget {
  const _SafetyNotesCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      key: const Key('roadmap_safety_notes'),
      width: double.infinity,
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.warningContainerDark
            : AppColors.warningContainerLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: (isDark ? AppColors.warningDark : AppColors.warning)
              .withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.health_and_safety_outlined,
                size: 20,
                color: isDark ? AppColors.warningDark : AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Safety Notes',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(text, style: theme.textTheme.bodySmall?.copyWith(height: 1.4)),
        ],
      ),
    );
  }
}

class _PhaseTimelineItem extends StatelessWidget {
  const _PhaseTimelineItem({
    required this.pathway,
    required this.phaseIndex,
    required this.isLast,
    required this.highlightTaskId,
    required this.highlightKey,
  });

  final PersistedPathway pathway;
  final int phaseIndex;
  final bool isLast;
  final String? highlightTaskId;
  final GlobalKey highlightKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = pathway.roadmap.phases[phaseIndex];
    final done = phase.tasks.where((t) => t.isCompleted).length;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                '${phase.phaseNumber}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 160,
                color: theme.colorScheme.outlineVariant,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: AppSpacing.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      phase.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (phase.description != null &&
                        phase.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        phase.description!.trim(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '$done of ${phase.tasks.length} tasks done'
                      '${phase.weeks == null || phase.weeks!.isEmpty ? '' : ' · ${phase.weeks}'}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final task in phase.tasks)
                      _TaskRow(
                        pathway: pathway,
                        task: task,
                        highlighted: task.taskId == highlightTaskId,
                        highlightKey: highlightKey,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.pathway,
    required this.task,
    required this.highlighted,
    required this.highlightKey,
  });

  final PersistedPathway pathway;
  final Task task;
  final bool highlighted;
  final GlobalKey highlightKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: highlighted ? highlightKey : Key('roadmap_task_${task.taskId}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: highlighted
          ? BoxDecoration(
              border: Border.all(color: theme.colorScheme.primary, width: 2),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
            )
          : null,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          leading: Icon(
            task.isCompleted
                ? Icons.check_circle_rounded
                : task.isSkipped
                ? Icons.skip_next_rounded
                : Icons.radio_button_unchecked_rounded,
            color: task.isCompleted
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
          ),
          title: Text(
            task.title,
            style: theme.textTheme.bodyMedium?.copyWith(
              decoration: task.isCompleted ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: task.durationMinutes > 0
              ? Text('${task.durationMinutes} min · ${task.frequency}')
              : Text(task.frequency),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () =>
              showTaskDetailSheet(context, pathway: pathway, task: task),
        ),
      ),
    );
  }
}
