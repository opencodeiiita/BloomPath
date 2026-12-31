import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';

/// Friendly empty state shown when the user has no active pathways yet.
class DashboardEmptyStateCard extends StatelessWidget {
  const DashboardEmptyStateCard({super.key, required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Card(
      key: const Key('dashboard_empty_state_card'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.spa_outlined,
                size: 32,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No active pathways yet',
              style: textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Pick a reviewed routine or build a custom wellness plan in Explore to see your daily habits here.',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              key: const Key('dashboard_explore_cta'),
              onPressed: onExplore,
              icon: const Icon(Icons.explore_outlined),
              label: const Text('Explore Pathways'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm celebration card shown when all of today's scheduled tasks are
/// completed or skipped (never shown when total task count is zero).
class DashboardCelebrationCard extends StatelessWidget {
  const DashboardCelebrationCard({
    super.key,
    required this.completedCount,
    required this.skippedCount,
  });

  final int completedCount;
  final int skippedCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark
        ? AppColors.successContainerDark
        : AppColors.successContainerLight;
    final accentColor = isDark ? AppColors.successDark : AppColors.success;
    final borderColor = accentColor.withValues(alpha: isDark ? 0.45 : 0.35);

    final title = skippedCount > 0
        ? 'Today\'s plan is wrapped up'
        : 'All daily habits complete';
    final subtitle = skippedCount > 0
        ? 'You checked in on every habit for today ($completedCount completed, $skippedCount skipped). Rest well and keep your rhythm.'
        : 'Every habit for today is complete. Take a quiet breath and carry this steady momentum into tomorrow.';

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.96, end: 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        key: const Key('dashboard_celebration_card'),
        padding: AppSpacing.cardPadding,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: isDark ? 0.22 : 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.eco_rounded, color: accentColor, size: 24),
            ),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
