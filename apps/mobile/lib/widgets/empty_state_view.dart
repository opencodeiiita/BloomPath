import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

part 'state_illustration.dart';

enum StateKind {
  empty(
    'A fresh start',
    'Choose a small habit to begin your daily routine.',
    'Browse templates',
    Icons.spa_outlined,
  ),
  offline(
    'You’re offline',
    'Check your connection and try again when you’re ready.',
    'Retry',
    Icons.wifi_off_rounded,
  ),
  quota(
    'Time for a pause',
    'You’ve reached today’s plan limit. Explore a curated template or come back tomorrow.',
    'Browse curated templates',
    Icons.hourglass_empty_rounded,
  ),
  error(
    'Something went wrong',
    'We couldn’t load this just now. Take a breath and try again.',
    'Retry',
    Icons.refresh_rounded,
  );

  const StateKind(this.title, this.subtitle, this.action, this.icon);
  final String title, subtitle, action;
  final IconData icon;
}

/// A bounded card that can also live inside a list. Omit callbacks to
/// show an informational state without inactive controls.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.kind,
    this.title,
    this.subtitle,
    this.primaryLabel,
    this.onPrimary,
    this.secondary,
  });
  final StateKind kind;
  final String? title, subtitle, primaryLabel;
  final VoidCallback? onPrimary;
  final ({String label, VoidCallback onPressed})? secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Material(
          color: colors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _StateIllustration(kind: kind),
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  header: true,
                  child: Text(
                    title ?? kind.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  subtitle ?? kind.subtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                if (onPrimary != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: onPrimary,
                    child: Text(
                      primaryLabel ?? kind.action,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                if (secondary case final action?) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: action.onPressed,
                    child: Text(action.label, textAlign: TextAlign.center),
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
