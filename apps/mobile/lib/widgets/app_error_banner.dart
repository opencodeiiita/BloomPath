import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/widgets/app_state_variant.dart';

/// Compact inline feedback banner for empty, offline, quota-exceeded, and error
/// states.
///
/// The parent owns retry and dismissal state. Calling [onDismiss] notifies the
/// parent to remove the banner rather than hiding it internally.
class AppErrorBanner extends StatelessWidget {
  const AppErrorBanner({
    super.key,
    required this.variant,
    required this.message,
    this.onRetry,
    this.onDismiss,
    this.retryLabel = 'Retry',
    this.dismissTooltip = 'Dismiss',
  });

  static const double _iconSize = 22;
  static const double _minTouchTarget = 48;
  static const double _contentGap = 12;

  final AppStateVariant variant;
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;
  final String retryLabel;
  final String dismissTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final palette = _bannerPaletteFor(theme, variant);
    final hasDismiss = onDismiss != null;
    final hasActions = onRetry != null || hasDismiss;

    final messageWidget = Semantics(
      container: true,
      liveRegion: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: hasActions ? _minTouchTarget : 0,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          child: Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );

    final retryButton = onRetry == null
        ? null
        : TextButton(
            key: const Key('app_error_banner_retry_button'),
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: palette.actionForeground,
              minimumSize: const Size(_minTouchTarget, _minTouchTarget),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              alignment: AlignmentDirectional.centerStart,
            ),
            child: Text(retryLabel, textAlign: TextAlign.start),
          );

    final dismissButton = hasDismiss
        ? IconButton(
            key: const Key('app_error_banner_dismiss_button'),
            tooltip: dismissTooltip,
            onPressed: onDismiss,
            constraints: const BoxConstraints(
              minWidth: _minTouchTarget,
              minHeight: _minTouchTarget,
            ),
            style: IconButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
            ),
            icon: const Icon(Icons.close_rounded, size: 20),
          )
        : null;

    final leadingIcon = ExcludeSemantics(
      child: SizedBox(
        width: _iconSize,
        height: hasActions ? _minTouchTarget : null,
        child: Center(
          child: Icon(palette.icon, size: _iconSize, color: palette.iconColor),
        ),
      ),
    );

    return Semantics(
      container: true,
      child: Material(
        color: palette.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            hasActions ? AppSpacing.xs : _contentGap,
            hasDismiss ? AppSpacing.xs : AppSpacing.md,
            hasActions ? AppSpacing.xs : _contentGap,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leadingIcon,
              const SizedBox(width: _contentGap),
              Expanded(
                child: retryButton == null
                    ? messageWidget
                    : Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.md,
                        children: [messageWidget, retryButton],
                      ),
              ),
              if (dismissButton != null) ...[
                const SizedBox(width: AppSpacing.xs),
                dismissButton,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

typedef _BannerPalette = ({
  Color background,
  Color border,
  IconData icon,
  Color iconColor,
  Color actionForeground,
});

_BannerPalette _bannerPaletteFor(ThemeData theme, AppStateVariant variant) {
  final colorScheme = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  final semantic = resolveStateSemanticColors(theme);

  return switch (variant) {
    AppStateVariant.empty => (
      background: colorScheme.primaryContainer,
      border: colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.22),
      icon: Icons.spa_outlined,
      iconColor: colorScheme.onPrimaryContainer,
      actionForeground: semantic.brandAction,
    ),
    AppStateVariant.offline => (
      background: colorScheme.surfaceContainer,
      border: colorScheme.outline,
      icon: Icons.wifi_off_rounded,
      iconColor: colorScheme.onSurfaceVariant,
      actionForeground: semantic.brandAction,
    ),
    AppStateVariant.quotaExceeded => (
      background: semantic.warningBackground,
      border: semantic.warningBorder,
      icon: Icons.hourglass_bottom_rounded,
      iconColor: semantic.warningIcon,
      actionForeground: semantic.warningAction,
    ),
    AppStateVariant.error => (
      background: colorScheme.errorContainer,
      border: colorScheme.error.withValues(alpha: isDark ? 0.45 : 0.30),
      icon: Icons.error_outline_rounded,
      iconColor: semantic.errorIcon,
      actionForeground: semantic.errorAction,
    ),
  };
}
