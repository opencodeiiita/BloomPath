import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/widgets/app_state_variant.dart';
import 'package:bloompath/widgets/state_illustration.dart';

/// Reusable, calm feedback panel for empty, offline, quota-exceeded, and error
/// states.
///
/// The caller owns navigation, retry policy, connectivity detection, and
/// scrolling. [secondaryLabel] and [onSecondary] must be provided together;
/// empty or whitespace-only [secondaryLabel] values are omitted at runtime.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.variant,
    required this.onPrimary,
    this.title,
    this.subtitle,
    this.primaryLabel,
    this.secondaryLabel,
    this.onSecondary,
    this.illustrationSize = 112,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.lg,
    ),
  }) : assert(
         (secondaryLabel == null) == (onSecondary == null),
         'secondaryLabel and onSecondary must be provided together.',
       );

  final AppStateVariant variant;
  final VoidCallback onPrimary;
  final String? title;
  final String? subtitle;
  final String? primaryLabel;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final double illustrationSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final defaults = _defaultsFor(variant);

    final resolvedTitle = title ?? defaults.title;
    final resolvedSubtitle = subtitle ?? defaults.subtitle;
    final resolvedPrimaryLabel = primaryLabel ?? defaults.primaryLabel;
    final secondaryText = secondaryLabel?.trim();

    final cardColor =
        theme.cardTheme.color ?? colorScheme.surfaceContainerLowest;

    return Semantics(
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Material(
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: StateIllustration(
                    variant: variant,
                    size: illustrationSize,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    resolvedTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                if (resolvedSubtitle.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    resolvedSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  key: const Key('empty_state_primary_action'),
                  onPressed: onPrimary,
                  child: Text(
                    resolvedPrimaryLabel,
                    textAlign: TextAlign.center,
                  ),
                ),
                if (onSecondary != null &&
                    secondaryText != null &&
                    secondaryText.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    key: const Key('empty_state_secondary_action'),
                    onPressed: onSecondary,
                    child: Text(secondaryText, textAlign: TextAlign.center),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef _StateDefaults = ({String title, String subtitle, String primaryLabel});

_StateDefaults _defaultsFor(AppStateVariant variant) {
  return switch (variant) {
    AppStateVariant.empty => (
      title: 'No pathways yet',
      subtitle: 'Pick a template to start your first pathway.',
      primaryLabel: 'Browse curated templates',
    ),
    AppStateVariant.offline => (
      title: 'You’re offline',
      subtitle: 'Check your connection and try again.',
      primaryLabel: 'Retry',
    ),
    AppStateVariant.quotaExceeded => (
      title: 'AI limit reached',
      subtitle: 'You can still explore curated templates.',
      primaryLabel: 'Browse curated templates',
    ),
    AppStateVariant.error => (
      title: 'Something went wrong',
      subtitle: 'We couldn’t load this page. Please try again.',
      primaryLabel: 'Retry',
    ),
  };
}
