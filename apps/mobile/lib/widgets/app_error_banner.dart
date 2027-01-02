import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:flutter/material.dart';

enum BannerKind { offline, quotaExceeded, error }

class AppErrorBanner extends StatelessWidget {
  const AppErrorBanner({
    super.key,
    required this.message,
    this.kind = BannerKind.error,
    this.onRetry,
    this.onDismiss,
  });

  final String message;
  final BannerKind kind;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final error = kind == BannerKind.error;
    final foreground = error
        ? colors.onErrorContainer
        : colors.onPrimaryContainer;
    final icon = switch (kind) {
      BannerKind.offline => Icons.wifi_off_rounded,
      BannerKind.quotaExceeded => Icons.hourglass_empty_rounded,
      BannerKind.error => Icons.error_outline_rounded,
    };
    return Material(
      color: error ? colors.errorContainer : colors.primaryContainer,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.xs),
            Icon(icon, color: foreground),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: foreground),
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: foreground,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                ),
                child: const Text('Retry'),
              ),
            if (onDismiss != null)
              IconButton(
                onPressed: onDismiss,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                color: foreground,
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
      ),
    );
  }
}
