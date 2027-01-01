import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'roadmap_detail_screen.dart';
import 'package:bloompath/providers/navigation_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/services/firestore_service.dart';

/// Displays active, paused, and archived pathways persisted for the user.
class RoadmapScreen extends ConsumerStatefulWidget {
  const RoadmapScreen({super.key});

  @override
  ConsumerState<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends ConsumerState<RoadmapScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final roadmapState = ref.watch(roadmapProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    if (roadmapState.isLoading && roadmapState.pathways.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (roadmapState.errorMessage != null && roadmapState.pathways.isEmpty) {
      return Center(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: colorScheme.error),
              const SizedBox(height: AppSpacing.md),
              Text(
                roadmapState.errorMessage!,
                style: textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.tonal(
                onPressed: () => ref.read(roadmapProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (roadmapState.pathways.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.route_outlined, size: 56, color: colorScheme.primary),
              const SizedBox(height: AppSpacing.md),
              Text(
                'No pathways started yet',
                style: textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Explore curated routines or generate a custom pathway to track your multi-week habits here.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonalIcon(
                key: const Key('empty_pathways_explore_button'),
                onPressed: () {
                  ref.read(selectedTabIndexProvider.notifier).setIndex(1);
                  GoRouter.maybeOf(context)?.go('/explore');
                },
                icon: const Icon(Icons.explore_outlined),
                label: const Text('Browse Explore'),
              ),
            ],
          ),
        ),
      );
    }

    final archived = [
      ...roadmapState.completedPathways,
      ...roadmapState.archivedPathways,
    ];
    final groups = [
      roadmapState.activePathways,
      roadmapState.pausedPathways,
      archived,
    ];
    final selected = groups[_tab];
    final labels = ['Active', 'Paused', 'Completed / Archived'];

    return RefreshIndicator(
      onRefresh: () => ref.read(roadmapProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.screenPadding,
        children: [
          Text('My Pathways', style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text('Make progress at your own pace.', style: textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: List.generate(
              labels.length,
              (index) => ChoiceChip(
                key: Key('pathway_tab_$index'),
                label: Text(labels[index]),
                selected: _tab == index,
                onSelected: (_) => setState(() => _tab = index),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (roadmapState.errorMessage != null)
            Text(
              roadmapState.errorMessage!,
              style: TextStyle(color: colorScheme.error),
            ),
          if (selected.isEmpty)
            Card(
              child: Padding(
                padding: AppSpacing.cardPadding,
                child: Column(
                  children: [
                    Icon(
                      Icons.spa_outlined,
                      color: colorScheme.primary,
                      size: 40,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'No ${labels[_tab].toLowerCase()} pathways',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _tab == 0
                          ? 'Resume a paused plan or explore a new routine.'
                          : 'Your pathways will appear here when their status changes.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ...selected.map(
            (pathway) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm + 4),
              child: _PersistedPathwayCard(
                pathway: pathway,
                isBusy: roadmapState.isMutating,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PersistedPathwayCard extends ConsumerWidget {
  const _PersistedPathwayCard({required this.pathway, required this.isBusy});

  final PersistedPathway pathway;
  final bool isBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final roadmap = pathway.roadmap;
    final isArchived = pathway.status == PathwayStatus.archived;

    return Card(
      key: Key('persisted_pathway_${pathway.id}'),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        onTap: () => _openPlan(context),
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs + 2,
                runSpacing: AppSpacing.xs,
                children: [
                  _BadgePill(
                    icon: pathway.isAiGenerated
                        ? Icons.auto_awesome_rounded
                        : Icons.verified_outlined,
                    label: pathway.isAiGenerated
                        ? 'Personalized AI'
                        : 'Curated Template',
                    backgroundColor: pathway.isAiGenerated
                        ? colorScheme.primaryContainer
                        : colorScheme.secondaryContainer,
                    foregroundColor: pathway.isAiGenerated
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                  ),
                  _BadgePill(
                    icon: Icons.schedule_rounded,
                    label: '${roadmap.estimatedDurationWeeks} week plan',
                    backgroundColor: colorScheme.surfaceContainer,
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                  _BadgePill(
                    label: _statusLabel(pathway.status),
                    backgroundColor: isArchived
                        ? colorScheme.surfaceContainerHigh
                        : colorScheme.surfaceContainer,
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(roadmap.title, style: textTheme.titleMedium),
              if (roadmap.description.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  roadmap.description.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${pathway.taskCount} ${pathway.taskCount == 1 ? 'task' : 'tasks'} · '
                '${roadmap.phases.length} ${roadmap.phases.length == 1 ? 'phase' : 'phases'}',
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openPlan(context),
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: const Text('View Plan'),
                  ),
                  if (pathway.status == PathwayStatus.active ||
                      pathway.status == PathwayStatus.paused)
                    TextButton.icon(
                      key: Key('toggle_pathway_${pathway.id}'),
                      onPressed: isBusy ? null : () => _toggle(context, ref),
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
                  if (!isArchived)
                    TextButton.icon(
                      key: Key('archive_pathway_${pathway.id}'),
                      onPressed: isBusy ? null : () => _archive(context, ref),
                      icon: const Icon(Icons.archive_outlined, size: 18),
                      label: const Text('Archive'),
                    ),
                  TextButton.icon(
                    key: Key('delete_pathway_${pathway.id}'),
                    onPressed: isBusy ? null : () => _delete(context, ref),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: colorScheme.error,
                    ),
                    label: Text(
                      'Delete',
                      style: TextStyle(color: colorScheme.error),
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

  void _openPlan(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RoadmapDetailScreen(pathwayId: pathway.id),
      ),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final notifier = ref.read(roadmapProvider.notifier);
      if (pathway.status == PathwayStatus.active) {
        await notifier.pausePathway(pathway.id);
      } else {
        await notifier.resumePathway(pathway.id);
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not change pathway status.')),
      );
    }
  }

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(roadmapProvider.notifier).archivePathway(pathway.id);
      messenger.showSnackBar(
        SnackBar(content: Text('Archived "${pathway.roadmap.title}"')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not archive pathway.')),
      );
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete pathway?'),
        content: Text(
          'This permanently removes "${pathway.roadmap.title}" and its tasks.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(roadmapProvider.notifier).deletePathway(pathway.id);
      messenger.showSnackBar(
        SnackBar(content: Text('Deleted "${pathway.roadmap.title}"')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete pathway.')),
      );
    }
  }

  static String _statusLabel(PathwayStatus status) => switch (status) {
    PathwayStatus.active => 'Active',
    PathwayStatus.paused => 'Paused',
    PathwayStatus.archived => 'Archived',
    PathwayStatus.completed => 'Completed',
  };
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData? icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
