import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/explore/roadmap_preview_screen.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/services/firestore_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'widgets/task_detail_sheet.dart';

typedef _TaskLocation = ({int phase, int index});

class RoadmapDetailScreen extends ConsumerStatefulWidget {
  const RoadmapDetailScreen({
    super.key,
    required this.pathwayId,
    this.highlightTaskId,
  });

  final String pathwayId;
  final String? highlightTaskId;

  @override
  ConsumerState<RoadmapDetailScreen> createState() =>
      _RoadmapDetailScreenState();
}

class _RoadmapDetailScreenState extends ConsumerState<RoadmapDetailScreen> {
  final _previews = <_TaskLocation, TaskPreview>{};
  final _highlightKey = GlobalKey();
  bool _highlightHandled = false;

  TaskPreview _preview(_TaskLocation location, Task task) =>
      _previews[location] ??
      TaskPreview(
        status: task.isCompleted
            ? TaskPreviewStatus.completed
            : TaskPreviewStatus.pending,
      );

  Future<void> _openTask(_TaskLocation location, Task task) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.88,
        child: TaskDetailSheet(
          task: task,
          preview: _preview(location, task),
          onChanged: (preview) {
            if (!mounted) return;
            setState(() => _previews[location] = preview);
          },
        ),
      ),
    );
  }

  Future<void> _toggle(PersistedPathway pathway) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final notifier = ref.read(roadmapProvider.notifier);
      if (pathway.status == PathwayStatus.paused) {
        await notifier.resumePathway(pathway.id);
      } else {
        await notifier.pausePathway(pathway.id);
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update pathway. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(roadmapProvider);
    final matches = state.pathways.where((item) => item.id == widget.pathwayId);
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pathway details')),
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator()
              : const Text('Pathway no longer available.'),
        ),
      );
    }
    final pathway = matches.first;
    final roadmap = pathway.roadmap;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final entries = <({Task task, _TaskLocation location})>[];
    for (var phase = 0; phase < roadmap.phases.length; phase++) {
      for (var index = 0; index < roadmap.phases[phase].tasks.length; index++) {
        entries.add((
          task: roadmap.phases[phase].tasks[index],
          location: (phase: phase, index: index),
        ));
      }
    }
    final completed = entries
        .where(
          (entry) =>
              _preview(entry.location, entry.task).status ==
              TaskPreviewStatus.completed,
        )
        .length;
    final progress = entries.isEmpty ? 0.0 : completed / entries.length;
    final highlightedEntries = entries.where(
      (entry) => entry.task.taskId == widget.highlightTaskId,
    );
    final highlighted = highlightedEntries.isEmpty
        ? null
        : highlightedEntries.first;
    if (!_highlightHandled && highlighted != null) {
      _highlightHandled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final target = _highlightKey.currentContext;
        if (target != null) {
          await Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 250),
            alignment: 0.15,
          );
        }
        if (mounted) await _openTask(highlighted.location, highlighted.task);
      });
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Pathway details')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    roadmap.category.toUpperCase(),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(roadmap.title, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(roadmap.description),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    color: colors.primaryContainer,
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 86,
                            height: 86,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox.expand(
                                  child: CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 7,
                                    backgroundColor:
                                        colors.surfaceContainerHigh,
                                    semanticsLabel: 'Pathway completion',
                                  ),
                                ),
                                Text(
                                  '${(progress * 100).round()}%',
                                  style: theme.textTheme.titleLarge,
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
                                  'Your progress',
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  '$completed of ${entries.length} tasks complete',
                                ),
                                Text(
                                  '${roadmap.estimatedDurationWeeks} week pathway',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        label: Text(switch (pathway.status) {
                          PathwayStatus.active => 'Active',
                          PathwayStatus.paused => 'Paused',
                          PathwayStatus.completed => 'Completed',
                          PathwayStatus.archived => 'Archived',
                        }),
                      ),
                      if (pathway.status == PathwayStatus.active ||
                          pathway.status == PathwayStatus.paused)
                        OutlinedButton.icon(
                          key: const Key('detail_toggle_pathway'),
                          onPressed: state.isMutating
                              ? null
                              : () => _toggle(pathway),
                          icon: Icon(
                            pathway.status == PathwayStatus.active
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          label: Text(
                            pathway.status == PathwayStatus.active
                                ? 'Pause'
                                : 'Resume',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: ExpansionTile(
                      key: const Key('detail_safety_notes'),
                      leading: const Icon(Icons.health_and_safety_outlined),
                      title: const Text('Safety Notes & Limitations'),
                      childrenPadding: AppSpacing.cardPadding,
                      children: [
                        if (roadmap.safetyDisclaimer.trim().isNotEmpty)
                          Text(roadmap.safetyDisclaimer),
                        const Text(
                          RoadmapPreviewScreen.defaultNonMedicalNotice,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Weekly milestones', style: theme.textTheme.titleLarge),
                  if (roadmap.milestones.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No milestones specified.'),
                    ),
                  ...roadmap.milestones.map(
                    (milestone) => Card(
                      child: ListTile(
                        leading: Icon(
                          milestone.isAchieved
                              ? Icons.check_circle
                              : Icons.flag_outlined,
                        ),
                        title: Text(
                          'Week ${milestone.weekNumber} · ${milestone.title}',
                        ),
                        subtitle: Text(
                          [milestone.goal, milestone.rewardBadge]
                              .whereType<String>()
                              .where((value) => value.isNotEmpty)
                              .join('\n'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Phase timeline', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  for (var i = 0; i < roadmap.phases.length; i++)
                    Card(
                      child: ExpansionTile(
                        key: Key('roadmap_phase_$i'),
                        initiallyExpanded:
                            i == 0 || highlighted?.location.phase == i,
                        leading: CircleAvatar(
                          child: Text('${roadmap.phases[i].phaseNumber}'),
                        ),
                        title: Text(roadmap.phases[i].title),
                        subtitle: Text(
                          roadmap.phases[i].weeks ??
                              '${roadmap.phases[i].tasks.length} tasks',
                        ),
                        children: [
                          if (roadmap.phases[i].description?.isNotEmpty ??
                              false)
                            Padding(
                              padding: AppSpacing.cardPadding,
                              child: Text(roadmap.phases[i].description!),
                            ),
                          for (
                            var j = 0;
                            j < roadmap.phases[i].tasks.length;
                            j++
                          )
                            _taskTile(
                              (phase: i, index: j),
                              roadmap.phases[i].tasks[j],
                              highlighted?.location,
                            ),
                          if (roadmap.phases[i].tasks.isEmpty)
                            const Padding(
                              padding: AppSpacing.cardPadding,
                              child: Text('No tasks in this phase.'),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _taskTile(
    _TaskLocation location,
    Task task,
    _TaskLocation? highlighted,
  ) {
    final preview = _preview(location, task);
    return ListTile(
      key: highlighted == location
          ? _highlightKey
          : Key('task_${location.phase}_${location.index}'),
      leading: Icon(switch (preview.status) {
        TaskPreviewStatus.completed => Icons.check_circle_outline,
        TaskPreviewStatus.skipped => Icons.skip_next_outlined,
        TaskPreviewStatus.pending => Icons.circle_outlined,
      }),
      title: Text(task.title),
      subtitle: Text(
        '${task.durationMinutes} min · ${preview.reminder ?? task.frequency}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _openTask(location, task),
    );
  }
}
