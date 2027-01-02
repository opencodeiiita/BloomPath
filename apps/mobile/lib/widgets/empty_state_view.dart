import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';

/// The edge cases BloomPath has to handle without ever feeling broken.
enum EmptyStateVariant { empty, offline, quotaExceeded, genericError }

/// A calm, reusable empty / offline / quota-exceeded / error state.
///
/// Copy is supplied per variant but every string can be overridden, and the
/// primary and secondary actions are optional. The layout scrolls instead of
/// overflowing, so it stays clean at 360px with 1.3x text scaling in both
/// Light and Dark themes.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    this.variant = EmptyStateVariant.empty,
    this.title,
    this.message,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.illustrationSize = 132,
  });

  final EmptyStateVariant variant;
  final String? title;
  final String? message;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final double illustrationSize;

  String get _defaultTitle {
    switch (variant) {
      case EmptyStateVariant.empty:
        return 'Nothing here yet';
      case EmptyStateVariant.offline:
        return 'You are offline';
      case EmptyStateVariant.quotaExceeded:
        return 'Daily AI limit reached';
      case EmptyStateVariant.genericError:
        return 'Something went wrong';
    }
  }

  String get _defaultMessage {
    switch (variant) {
      case EmptyStateVariant.empty:
        return 'Your first pathway will grow here. Start from a curated '
            'template and make it yours.';
      case EmptyStateVariant.offline:
        return 'Your plans and check-ins are safe. BloomPath will sync again '
            'as soon as you are back online.';
      case EmptyStateVariant.quotaExceeded:
        return 'You have used today\'s plan generations. Curated templates '
            'still work, and new plans unlock tomorrow.';
      case EmptyStateVariant.genericError:
        return 'This one is on us, not you. Try again in a moment, or keep '
            'going with a curated template.';
    }
  }

  String get _defaultPrimaryLabel {
    switch (variant) {
      case EmptyStateVariant.empty:
        return 'Browse Curated Templates';
      case EmptyStateVariant.offline:
        return 'Retry';
      case EmptyStateVariant.quotaExceeded:
        return 'Browse Curated Templates';
      case EmptyStateVariant.genericError:
        return 'Retry';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final heading = title ?? _defaultTitle;
    final body = message ?? _defaultMessage;
    final primaryLabel = primaryActionLabel ?? _defaultPrimaryLabel;

    return Semantics(
      container: true,
      label: '$heading. $body',
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      size: Size.square(illustrationSize),
                      painter: _illustrationPainter(context, colorScheme),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (onPrimaryAction != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: onPrimaryAction,
                      child: Text(
                        primaryLabel,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                if (onSecondaryAction != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  TextButton(
                    onPressed: onSecondaryAction,
                    child: Text(
                      secondaryActionLabel ?? 'Not now',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  CustomPainter _illustrationPainter(
    BuildContext context,
    ColorScheme colorScheme,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = switch (variant) {
      EmptyStateVariant.empty => colorScheme.primary,
      EmptyStateVariant.offline => colorScheme.onSurfaceVariant,
      EmptyStateVariant.quotaExceeded =>
        isDark ? AppColors.warningDark : AppColors.warning,
      EmptyStateVariant.genericError =>
        isDark ? AppColors.errorDark : AppColors.error,
    };
    final halo = switch (variant) {
      EmptyStateVariant.empty => colorScheme.primaryContainer,
      EmptyStateVariant.offline => colorScheme.surfaceContainerHighest,
      EmptyStateVariant.quotaExceeded =>
        isDark
            ? AppColors.warningContainerDark
            : AppColors.warningContainerLight,
      EmptyStateVariant.genericError =>
        isDark ? AppColors.errorContainerDark : AppColors.errorContainerLight,
    };

    switch (variant) {
      case EmptyStateVariant.empty:
        return _SproutPainter(accent: accent, halo: halo);
      case EmptyStateVariant.offline:
        return _OfflinePainter(
          accent: accent,
          halo: halo,
          cut: colorScheme.surface,
        );
      case EmptyStateVariant.quotaExceeded:
        return _QuotaPainter(accent: accent, halo: halo);
      case EmptyStateVariant.genericError:
        return _ErrorPainter(accent: accent, halo: halo);
    }
  }
}

/// A small sprout in a pot: growth that has not started yet.
class _SproutPainter extends CustomPainter {
  const _SproutPainter({required this.accent, required this.halo});

  final Color accent;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final haloPaint = Paint()..color = halo.withValues(alpha: 0.55);
    canvas.drawCircle(center, s * 0.46, haloPaint);

    final stem = Paint()
      ..color = accent
      ..strokeWidth = s * 0.045
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(center.dx, center.dy + s * 0.16),
      Offset(center.dx, center.dy - s * 0.16),
      stem,
    );

    final leaf = Paint()..color = accent;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - s * 0.12, center.dy - s * 0.12),
        width: s * 0.26,
        height: s * 0.16,
      ),
      leaf,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + s * 0.12, center.dy - s * 0.2),
        width: s * 0.26,
        height: s * 0.16,
      ),
      leaf,
    );

    final pot = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + s * 0.24),
        width: s * 0.34,
        height: s * 0.22,
      ),
      Radius.circular(s * 0.05),
    );
    canvas.drawRRect(
      pot,
      Paint()
        ..color = accent.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.04,
    );
  }

  @override
  bool shouldRepaint(_SproutPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.halo != halo;
}

/// A cloud with a quiet break in it: the network is not there right now.
class _OfflinePainter extends CustomPainter {
  const _OfflinePainter({
    required this.accent,
    required this.halo,
    required this.cut,
  });

  final Color accent;
  final Color halo;
  final Color cut;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      s * 0.46,
      Paint()..color = halo.withValues(alpha: 0.55),
    );

    final cloud = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx - s * 0.09, center.dy - s * 0.02),
          radius: s * 0.14,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx + s * 0.09, center.dy + s * 0.01),
          radius: s * 0.11,
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            center.dx - s * 0.23,
            center.dy + s * 0.02,
            s * 0.44,
            s * 0.12,
          ),
          Radius.circular(s * 0.06),
        ),
      );
    canvas.drawPath(cloud, Paint()..color = accent.withValues(alpha: 0.9));

    final slash = Paint()
      ..color = cut
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - s * 0.19, center.dy + s * 0.2),
      Offset(center.dx + s * 0.19, center.dy - s * 0.2),
      slash,
    );
  }

  @override
  bool shouldRepaint(_OfflinePainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.halo != halo ||
      oldDelegate.cut != cut;
}

/// A half-filled gauge: today's allowance is spent.
class _QuotaPainter extends CustomPainter {
  const _QuotaPainter({required this.accent, required this.halo});

  final Color accent;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      s * 0.46,
      Paint()..color = halo.withValues(alpha: 0.55),
    );

    final track = Paint()
      ..color = accent.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(center: center, radius: s * 0.26);
    canvas.drawArc(rect, math.pi * 0.75, math.pi * 1.5, false, track);

    final fill = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi * 0.75, math.pi * 1.5 * 0.72, false, fill);

    canvas.drawCircle(center, s * 0.045, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_QuotaPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.halo != halo;
}

/// A calm alert mark: something failed, nothing is lost.
class _ErrorPainter extends CustomPainter {
  const _ErrorPainter({required this.accent, required this.halo});

  final Color accent;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      s * 0.46,
      Paint()..color = halo.withValues(alpha: 0.55),
    );

    final ring = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.05;
    canvas.drawCircle(center, s * 0.26, ring);

    final mark = Paint()
      ..color = accent
      ..strokeWidth = s * 0.055
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx, center.dy - s * 0.13),
      Offset(center.dx, center.dy + s * 0.03),
      mark,
    );
    canvas.drawCircle(
      Offset(center.dx, center.dy + s * 0.13),
      s * 0.035,
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(_ErrorPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.halo != halo;
}
