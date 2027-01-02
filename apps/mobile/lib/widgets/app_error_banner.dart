import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';

/// The tone of an inline banner. Each tone maps to its own icon and palette.
enum AppErrorBannerTone { error, offline, quotaExceeded }

/// A compact inline banner for errors, offline notices and spent quotas.
///
/// The message wraps inside the available width and the actions sit under it,
/// so the banner stays inside 360px even at 1.3x text scaling in Light and
/// Dark themes.
class AppErrorBanner extends StatelessWidget {
  const AppErrorBanner({
    super.key,
    required this.message,
    this.tone = AppErrorBannerTone.error,
    this.onRetry,
    this.retryLabel = 'Retry',
    this.onDismiss,
    this.dismissTooltip = 'Dismiss',
  });

  final String message;
  final AppErrorBannerTone tone;
  final VoidCallback? onRetry;
  final String retryLabel;
  final VoidCallback? onDismiss;
  final String dismissTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final (Color accent, Color container, IconData icon) = switch (tone) {
      AppErrorBannerTone.error => (
        isDark ? AppColors.errorDark : AppColors.error,
        isDark ? AppColors.errorContainerDark : AppColors.errorContainerLight,
        Icons.error_outline_rounded,
      ),
      AppErrorBannerTone.offline => (
        colorScheme.onSurfaceVariant,
        colorScheme.surfaceContainerHighest,
        Icons.cloud_off_rounded,
      ),
      AppErrorBannerTone.quotaExceeded => (
        isDark ? AppColors.warningDark : AppColors.warning,
        isDark
            ? AppColors.warningContainerDark
            : AppColors.warningContainerLight,
        Icons.hourglass_bottom_rounded,
      ),
    };

    final hasActions = onRetry != null;

    return Semantics(
      container: true,
      liveRegion: true,
      label: message,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: container,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                      height: 1.35,
                    ),
                  ),
                  if (hasActions) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        TextButton(
                          onPressed: onRetry,
                          style: TextButton.styleFrom(
                            foregroundColor: accent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            minimumSize: const Size(0, 36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(retryLabel),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (onDismiss != null)
              IconButton(
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, size: 18, color: accent),
                tooltip: dismissTooltip,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              )
            else
              const SizedBox(width: AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}
