import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/roadmap/roadmap_detail_screen.dart';
import 'package:bloompath/providers/navigation_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/services/firestore_service.dart';

/// My Pathways: Active / Paused / Completed-Archived tabs with pause,
/// resume, archive, and confirmed delete actions.
class RoadmapScreen extends ConsumerWidget {
  const RoadmapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    final tabs = <(String, List<PersistedPathway>)>[
      ('Active', roadmapState.activePathways),
      ('Paused', roadmapState.pausedPathways),
      ('Completed / Archived', roadmapState.completedArchivedPathways),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final (label, items) in tabs)
                Tab(text: '$label (${items.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final (label, items) in tabs)
                  _PathwayTabList(
                    label: label,
                    pathways: items,
                    isBusy: roadmapState.isMutating,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PathwayTabList extends ConsumerWidget {
  const _PathwayTabList({
    required this.label,
    required this.pathways,
    required this.isBusy,
  });

  final String label;
  final List<PersistedPathway> pathways;
  final bool isBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pathways.isEmpty) {
      final theme = Theme.of(context);
      return Center(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.route_outlined,
                size: 44,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'No $label pathways',
                style: theme.textTheme.titleSmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(roadmapProvider.notifier).refresh(),
      child: ListView.builder(
        padding: AppSpacing.screenPadding,
        itemCount: pathways.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm + 4),
          child: _PersistedPathwayCard(
            pathway: pathways[index],
            isBusy: isBusy,
          ),
        ),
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
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(context),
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
              LinearProgressIndicator(
                value: pathway.progress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${pathway.completedTaskCount} of ${pathway.taskCount} done '
                '(${(pathway.progress * 100).round()}%)',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openDetail(context),
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: const Text('View Plan'),
                  ),
                  if (pathway.status == PathwayStatus.active)
                    TextButton.icon(
                      key: Key('pause_pathway_${pathway.id}'),
                      onPressed: isBusy
                          ? null
                          : () =>
                                _setStatus(context, ref, PathwayStatus.paused),
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: const Text('Pause'),
                    ),
                  if (pathway.status == PathwayStatus.paused)
                    TextButton.icon(
                      key: Key('resume_pathway_${pathway.id}'),
                      onPressed: isBusy
                          ? null
                          : () =>
                                _setStatus(context, ref, PathwayStatus.active),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Resume'),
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

  void _openDetail(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/pathways/detail/${pathway.id}');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            RoadmapDetailScreen(pathwayId: pathway.id, pathway: pathway),
      ),
    );
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    PathwayStatus status,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(roadmapProvider.notifier)
          .setPathwayStatus(pathway.id, status);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            status == PathwayStatus.paused
                ? 'Paused "${pathway.roadmap.title}"'
                : 'Resumed "${pathway.roadmap.title}"',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update pathway.')),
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
          '"${pathway.roadmap.title}" and its tasks will be permanently '
          'deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_delete_pathway'),
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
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
