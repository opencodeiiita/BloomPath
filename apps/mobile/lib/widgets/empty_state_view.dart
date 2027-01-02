import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:flutter/material.dart';

part 'state_illustrations.dart';

/// Default copy and recovery actions for each state.
enum EmptyStateVariant {
  empty(
    title: 'Your garden is ready',
    subtitle:
        'Pick a curated template or build your own wellness plan, '
        'one habit at a time.',
    primary: 'Browse Curated Templates',
    secondary: 'Create a Plan',
  ),
  offline(
    title: "You're offline right now",
    subtitle:
        "Your saved plans are still here. Reconnect when you're "
        'ready to sync your progress.',
    primary: 'Retry',
    secondary: 'View Saved Plans',
  ),
  quotaExceeded(
    title: 'Daily AI limit reached',
    subtitle:
        'Explore our curated wellness templates for your next plan '
        'or try again tomorrow.',
    primary: 'Browse Curated Templates',
    secondary: 'Try Again',
  ),
  error(
    title: "Something didn't load",
    subtitle:
        'Your progress is safe. You can try again now or come back '
        "whenever you're ready.",
    primary: 'Retry',
    secondary: 'Go Back',
  );

  const EmptyStateVariant({
    required this.title,
    required this.subtitle,
    required this.primary,
    required this.secondary,
  });

  final String title;
  final String subtitle;
  final String primary;
  final String secondary;
}

/// A centered state with optional actions. Each button is shown only when
/// its callback is supplied. For quota limits, connect [onPrimaryAction] to
/// the curated templates so people can still start a plan.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    this.variant = EmptyStateVariant.empty,
    this.title,
    this.subtitle,
    this.illustration,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  const EmptyStateView.empty({
    super.key,
    this.title,
    this.subtitle,
    this.illustration,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  }) : variant = EmptyStateVariant.empty;

  const EmptyStateView.offline({
    super.key,
    this.title,
    this.subtitle,
    this.illustration,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  }) : variant = EmptyStateVariant.offline;

  const EmptyStateView.quotaExceeded({
    super.key,
    this.title,
    this.subtitle,
    this.illustration,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  }) : variant = EmptyStateVariant.quotaExceeded;

  const EmptyStateView.error({
    super.key,
    this.title,
    this.subtitle,
    this.illustration,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  }) : variant = EmptyStateVariant.error;

  final EmptyStateVariant variant;
  final String? title;
  final String? subtitle;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// Replaces the botanical artwork. Keep any essential information in the
  /// title or subtitle, as the illustration is decorative.
  final Widget? illustration;

  // Preserve the full touch target on desktop and give long labels room to wrap.
  static final _actionStyle = ButtonStyle(
    visualDensity: VisualDensity.standard,
    padding: WidgetStatePropertyAll(
      AppSpacing.buttonPadding.copyWith(
        left: AppSpacing.md,
        right: AppSpacing.md,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight <= 640;
        final content = Padding(
          padding: AppSpacing.screenPadding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _buildCard(Theme.of(context), compact: compact),
          ),
        );

        // In a list, leave scrolling to the parent.
        return Semantics(
          container: true,
          child: Center(
            child: constraints.hasBoundedHeight
                ? SingleChildScrollView(primary: false, child: content)
                : content,
          ),
        );
      },
    );
  }

  Widget _buildCard(ThemeData theme, {required bool compact}) {
    final artwork = ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: compact ? 104 : _StatePainter.extent,
          child:
              illustration ??
              CustomPaint(painter: _StatePainter(variant, theme.colorScheme)),
        ),
      ),
    );

    return Card(
      semanticContainer: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: artwork),
            SizedBox(height: compact ? AppSpacing.sm : AppSpacing.md),
            Semantics(
              container: true,
              header: true,
              child: Text(
                title ?? variant.title,
                textAlign: TextAlign.center,
                style: compact
                    ? theme.textTheme.titleLarge
                    : theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              subtitle ?? variant.subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (onPrimaryAction != null || onSecondaryAction != null)
              const SizedBox(height: AppSpacing.lg),
            if (onPrimaryAction != null)
              FilledButton(
                style: _actionStyle,
                onPressed: onPrimaryAction,
                child: Text(
                  primaryActionLabel ?? variant.primary,
                  textAlign: TextAlign.center,
                ),
              ),
            if (onPrimaryAction != null && onSecondaryAction != null)
              const SizedBox(height: AppSpacing.sm),
            if (onSecondaryAction != null)
              OutlinedButton(
                style: _actionStyle,
                onPressed: onSecondaryAction,
                child: Text(
                  secondaryActionLabel ?? variant.secondary,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
