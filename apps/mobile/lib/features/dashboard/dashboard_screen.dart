import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/dashboard/dashboard_provider.dart';
import 'package:bloompath/features/dashboard/widgets/active_pathways_strip.dart';
import 'package:bloompath/features/dashboard/widgets/completion_ring_card.dart';
import 'package:bloompath/features/dashboard/widgets/dashboard_dialogs.dart';
import 'package:bloompath/features/dashboard/widgets/dashboard_states.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/navigation_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/user_provider.dart';
import 'package:bloompath/widgets/streak_pill.dart';
import 'package:bloompath/widgets/task_card.dart';

enum _TaskAction { toggleComplete, toggleSkip, modifyTask, editReminder }

/// BloomPath Home Dashboard displaying greeting & streak, today's completion
/// ring, active pathways, and today's daily habit checklist.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardState = ref.watch(dashboardProvider);
    final userProfile = ref.watch(userProfileProvider);
    final authUser = ref.watch(authStateProvider).valueOrNull;

    final profileName = userProfile?.displayName.trim() ?? '';
    final authName = authUser?.displayName?.trim() ?? '';
    final resolvedName = profileName.isNotEmpty ? profileName : authName;
    final streakDays = userProfile?.streakDays ?? 0;

    return RefreshIndicator(
      onRefresh: () => ref.read(roadmapProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: _DashboardHeader(
              displayName: resolvedName,
              streakDays: streakDays,
              subtitle: _headerSubtitle(dashboardState),
            ),
          ),
          const SizedBox(height: AppSpacing.md + 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: CompletionRingCard(state: dashboardState),
          ),
          const SizedBox(height: AppSpacing.lg),
          ..._buildBodySections(context, ref, dashboardState),
        ],
      ),
    );
  }

  List<Widget> _buildBodySections(
    BuildContext context,
    WidgetRef ref,
    DashboardState state,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    if (state.isLoading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (state.errorMessage != null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 40,
                    color: colorScheme.error,
                  ),
                  const SizedBox(height: AppSpacing.sm + 4),
                  Text(
                    state.errorMessage!,
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () =>
                        ref.read(roadmapProvider.notifier).refresh(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    if (!state.hasActivePathways) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: DashboardEmptyStateCard(
            onExplore: () => _navigateToTab(context, ref, 1, '/explore'),
          ),
        ),
      ];
    }

    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _SectionTitleRow(
          title: 'Active Pathways',
          actionLabel: 'See all',
          onAction: () => _navigateToTab(context, ref, 2, '/pathways'),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      ActivePathwaysStrip(
        summaries: state.pathways,
        onOpenPathways: () => _navigateToTab(context, ref, 2, '/pathways'),
      ),
      if (state.isAllComplete) ...[
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: DashboardCelebrationCard(
            completedCount: state.completedTaskCount,
            skippedCount: state.skippedTaskCount,
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _SectionTitleRow(
          title: 'Today\'s Checklist',
          trailingCount: state.todayTasks.isEmpty
              ? null
              : '${state.handledTaskCount}/${state.totalTaskCount}',
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (state.todayTasks.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Card(
            child: Padding(
              padding: AppSpacing.cardPadding,
              child: Text(
                'No tasks are scheduled for today in your active pathways.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        )
      else
        for (final item in state.todayTasks)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.sm + 4,
            ),
            child: TaskCard(
              key: Key('dashboard_task_${item.keyId}'),
              title: item.title,
              pathwayLabel: item.pathwayTitle,
              durationMinutes: item.durationMinutes,
              reminderTime: item.reminderTime,
              isCompleted: item.isCompleted,
              isSkipped: item.isSkipped,
              onToggle: () => ref
                  .read(dashboardControllerProvider.notifier)
                  .toggleComplete(item),
              trailing: _TaskQuickActionsMenu(
                item: item,
                onSelected: (action) =>
                    _handleTaskAction(context, ref, item, action),
              ),
            ),
          ),
    ];
  }

  void _navigateToTab(
    BuildContext context,
    WidgetRef ref,
    int tabIndex,
    String route,
  ) {
    ref.read(selectedTabIndexProvider.notifier).setIndex(tabIndex);
    GoRouter.maybeOf(context)?.go(route);
  }

  Future<void> _handleTaskAction(
    BuildContext context,
    WidgetRef ref,
    DashboardTaskItem item,
    _TaskAction action,
  ) async {
    final controller = ref.read(dashboardControllerProvider.notifier);
    switch (action) {
      case _TaskAction.toggleComplete:
        controller.toggleComplete(item);
      case _TaskAction.toggleSkip:
        controller.toggleSkip(item);
      case _TaskAction.modifyTask:
        final draft = await showModifyTaskDialog(context, item: item);
        if (draft == null || !context.mounted) return;
        controller.updateTaskDetails(
          item,
          title: draft.title,
          durationMinutes: draft.durationMinutes,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Task updated for today\'s dashboard preview.'),
          ),
        );
      case _TaskAction.editReminder:
        final nextReminder = await showEditReminderDialog(context, item: item);
        if (nextReminder == null || !context.mounted) return;
        controller.updateReminderTime(item, nextReminder);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reminder preview set to $nextReminder.')),
        );
    }
  }

  static String _headerSubtitle(DashboardState state) {
    if (!state.hasActivePathways) {
      return 'Start a pathway to shape your daily rhythm.';
    }
    if (state.isAllComplete) {
      return 'Every habit for today is accounted for.';
    }
    return 'A little progress is still progress.';
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.displayName,
    required this.streakDays,
    required this.subtitle,
  });

  final String displayName;
  final int streakDays;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final now = DateTime.now();
    final greetingPrefix = _timeGreeting(now.hour);
    final greetingText = displayName.isNotEmpty
        ? '$greetingPrefix, $displayName.'
        : '$greetingPrefix.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                _formatDateCaption(now),
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              StreakPill(streakDays: streakDays),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          greetingText,
          key: const Key('dashboard_greeting_text'),
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          subtitle,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  static String _timeGreeting(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String _formatDateCaption(DateTime date) {
    const weekdays = <String>[
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    const months = <String>[
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
  }
}

class _SectionTitleRow extends StatelessWidget {
  const _SectionTitleRow({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.trailingCount,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? trailingCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (trailingCount != null)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 2,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            ),
            child: Text(
              trailingCount!,
              style: textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _TaskQuickActionsMenu extends StatelessWidget {
  const _TaskQuickActionsMenu({required this.item, required this.onSelected});

  final DashboardTaskItem item;
  final ValueChanged<_TaskAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_TaskAction>(
      key: Key('task_actions_${item.keyId}'),
      tooltip: 'Task actions',
      onSelected: onSelected,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(
        Icons.more_vert_rounded,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      itemBuilder: (context) => [
        PopupMenuItem<_TaskAction>(
          value: _TaskAction.toggleComplete,
          child: Text(item.isCompleted ? 'Undo completion' : 'Mark complete'),
        ),
        PopupMenuItem<_TaskAction>(
          value: _TaskAction.toggleSkip,
          child: Text(item.isSkipped ? 'Undo skip' : 'Skip for today'),
        ),
        const PopupMenuItem<_TaskAction>(
          value: _TaskAction.modifyTask,
          child: Text('Modify Task'),
        ),
        const PopupMenuItem<_TaskAction>(
          value: _TaskAction.editReminder,
          child: Text('Edit Reminder'),
        ),
      ],
    );
  }
}
