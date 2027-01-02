import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:flutter/material.dart';

part 'botanical_art.dart';

enum EmptyState {
  empty(
    'Room to grow',
    'Start with one small step. Your first plan will appear here.',
    'Create a plan',
  ),
  offline(
    'You’re offline',
    'Check your connection and try again when you’re ready.',
    'Retry',
  ),
  quotaExceeded(
    'Time for a pause',
    'You’ve reached your plan limit. Explore a ready-made template in the meantime.',
    'Browse curated templates',
  ),
  error(
    'Something went wrong',
    'We couldn’t load this page. Give it another try in a moment.',
    'Retry',
  );

  const EmptyState(this.title, this.subtitle, this.action);
  final String title;
  final String subtitle;
  final String action;
}

/// A self-contained feedback card. Navigation and retries stay with the caller.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.state,
    required this.onPrimary,
    this.title,
    this.subtitle,
    this.primaryLabel,
    this.secondaryLabel,
    this.onSecondary,
  }) : assert((secondaryLabel == null) == (onSecondary == null));

  final EmptyState state;
  final String? title;
  final String? subtitle;
  final String? primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    size: const Size(200, 148),
                    painter: _BotanicalArt(state, theme.colorScheme),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Semantics(
                    header: true,
                    child: Text(
                      title ?? state.title,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    subtitle ?? state.subtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onPrimary,
                      child: Text(
                        primaryLabel ?? state.action,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  if (onSecondary != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: onSecondary,
                      child: Text(secondaryLabel!, textAlign: TextAlign.center),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
