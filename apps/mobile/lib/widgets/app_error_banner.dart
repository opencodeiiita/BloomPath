import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:flutter/material.dart';

/// The condition a banner describes. Only an error uses the error palette.
enum AppErrorBannerVariant {
  error(Icons.error_outline_rounded),
  offline(Icons.cloud_off_rounded),
  quotaExceeded(Icons.hourglass_top_rounded),
  warning(Icons.warning_amber_rounded);

  const AppErrorBannerVariant(this._icon);

  final IconData _icon;
}

/// An inline, announced message with independent retry and dismiss actions.
///
/// Omit a callback to hide its control. The parent owns visibility so it can
/// clear the banner on dismissal or after a successful retry.
class AppErrorBanner extends StatelessWidget {
  const AppErrorBanner({
    super.key,
    required this.message,
    this.title,
    this.variant = AppErrorBannerVariant.error,
    this.onRetry,
    this.retryLabel = _defaultRetryLabel,
    this.onDismiss,
    this.dismissTooltip = _defaultDismissTooltip,
    this.margin,
  });

  const AppErrorBanner.error({
    super.key,
    required this.message,
    this.title,
    this.onRetry,
    this.retryLabel = _defaultRetryLabel,
    this.onDismiss,
    this.dismissTooltip = _defaultDismissTooltip,
    this.margin,
  }) : variant = AppErrorBannerVariant.error;

  const AppErrorBanner.offline({
    super.key,
    required this.message,
    this.title,
    this.onRetry,
    this.retryLabel = _defaultRetryLabel,
    this.onDismiss,
    this.dismissTooltip = _defaultDismissTooltip,
    this.margin,
  }) : variant = AppErrorBannerVariant.offline;

  const AppErrorBanner.quotaExceeded({
    super.key,
    required this.message,
    this.title,
    this.onRetry,
    this.retryLabel = _defaultRetryLabel,
    this.onDismiss,
    this.dismissTooltip = _defaultDismissTooltip,
    this.margin,
  }) : variant = AppErrorBannerVariant.quotaExceeded;

  const AppErrorBanner.warning({
    super.key,
    required this.message,
    this.title,
    this.onRetry,
    this.retryLabel = _defaultRetryLabel,
    this.onDismiss,
    this.dismissTooltip = _defaultDismissTooltip,
    this.margin,
  }) : variant = AppErrorBannerVariant.warning;

  static const _defaultRetryLabel = 'Retry';
  static const _defaultDismissTooltip = 'Dismiss';

  final AppErrorBannerVariant variant;
  final String message;
  final String? title;
  final VoidCallback? onRetry;
  final String retryLabel;
  final VoidCallback? onDismiss;
  final String dismissTooltip;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final (background, accent) = switch (variant) {
      AppErrorBannerVariant.error => (colors.errorContainer, colors.error),
      _ when isDark => (AppColors.warningContainerDark, AppColors.warningDark),
      _ => (AppColors.warningContainerLight, AppColors.warning),
    };

    // Deepen light-mode amber and red for small text on tinted surfaces.
    final foreground = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.9 : 0.6),
      colors.onSurface,
    );
    final tint = accent.withValues(alpha: 0.12);

    final copy = Container(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          if (title != null) Text(title!, style: theme.textTheme.titleMedium),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    // Give the copy the full available width. Retry shares the line only
    // when both fit at the user's actual font size.
    final content = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      children: [
        copy,
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.standard,
              foregroundColor: foreground,
              backgroundColor: tint,
            ),
            child: Text(retryLabel, textAlign: TextAlign.center),
          ),
      ],
    );

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            side: BorderSide(color: accent.withValues(alpha: 0.32)),
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.sm,
              onDismiss == null ? AppSpacing.md : AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: CircleAvatar(
                    radius: AppSpacing.md,
                    backgroundColor: tint,
                    foregroundColor: foreground,
                    child: Icon(variant._icon),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
                Expanded(child: content),
                if (onDismiss != null)
                  IconButton(
                    onPressed: onDismiss,
                    tooltip: dismissTooltip,
                    visualDensity: VisualDensity.standard,
                    constraints: const BoxConstraints.tightFor(
                      width: kMinInteractiveDimension,
                      height: kMinInteractiveDimension,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
