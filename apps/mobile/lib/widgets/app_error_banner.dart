import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/widgets/empty_state_view.dart';
import 'package:flutter/material.dart';

/// Inline notice. Its parent controls visibility after dismissal.
class AppErrorBanner extends StatelessWidget {
  const AppErrorBanner({
    super.key,
    this.kind = StateKind.error,
    this.message,
    this.onRetry,
    this.onDismiss,
    this.retryLabel = 'Retry',
  });
  final StateKind kind;
  final String? message;
  final VoidCallback? onRetry, onDismiss;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = switch (kind) {
      StateKind.error => colors.errorContainer,
      StateKind.empty => colors.secondaryContainer,
      StateKind.offline => colors.surfaceContainerHigh,
      StateKind.quota => colors.primaryContainer,
    };
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(kind.icon, color: colors.onSurface, size: 22),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Text(
                        message ?? kind.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  if (onRetry != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: colors.onSurface,
                      ),
                      onPressed: onRetry,
                      child: Text(retryLabel),
                    ),
                ],
              ),
            ),
            if (onDismiss != null)
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
      ),
    );
  }
}
