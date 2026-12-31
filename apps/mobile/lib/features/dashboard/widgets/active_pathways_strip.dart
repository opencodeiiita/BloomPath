import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/dashboard/dashboard_provider.dart';

/// Horizontally scrollable strip of active pathway cards with category,
/// origin badge, and overall progress indicator.
class ActivePathwaysStrip extends StatelessWidget {
  const ActivePathwaysStrip({
    super.key,
    required this.summaries,
    required this.onOpenPathways,
  });

  final List<DashboardPathwaySummary> summaries;
  final VoidCallback onOpenPathways;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = math.min(268.0, math.max(220.0, screenWidth * 0.72));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < summaries.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm + 4),
              SizedBox(
                width: cardWidth,
                child: _ActivePathwayCard(
                  summary: summaries[i],
                  onTap: onOpenPathways,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActivePathwayCard extends StatelessWidget {
  const _ActivePathwayCard({required this.summary, required this.onTap});

  final DashboardPathwaySummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final pathway = summary.pathway;
    final roadmap = pathway.roadmap;
    final categoryLabel = _formatCategory(roadmap.category);
    final originLabel = pathway.isAiGenerated ? 'AI Plan' : 'Curated';
    final percent = (summary.progress * 100).round();

    return Semantics(
      button: true,
      label:
          '${roadmap.title}, $categoryLabel, $originLabel, ${summary.completedCount} of ${summary.totalCount} tasks complete',
      child: Card(
        key: Key('dashboard_pathway_card_${pathway.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.xs + 2,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _MiniTag(
                      label: categoryLabel,
                      background: colorScheme.primaryContainer,
                      foreground: colorScheme.onPrimaryContainer,
                    ),
                    _MiniTag(
                      icon: pathway.isAiGenerated
                          ? Icons.auto_awesome_rounded
                          : Icons.verified_outlined,
                      label: originLabel,
                      background: colorScheme.surfaceContainer,
                      foreground: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm + 2),
                Text(
                  roadmap.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '${summary.completedCount} / ${summary.totalCount} tasks',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '$percent%',
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs + 2),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  child: LinearProgressIndicator(
                    value: summary.progress,
                    minHeight: 6,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatCategory(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Wellness';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData? icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
