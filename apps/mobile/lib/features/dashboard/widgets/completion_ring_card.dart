import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/dashboard/dashboard_provider.dart';

/// Displays today's task completion count, percentage, and an animated
/// circular progress ring in BloomPath's botanical palette.
class CompletionRingCard extends StatelessWidget {
  const CompletionRingCard({super.key, required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final total = state.totalTaskCount;
    final handled = state.handledTaskCount;
    final completed = state.completedTaskCount;
    final skipped = state.skippedTaskCount;
    final ratio = state.completionRatio;
    final percent = state.completionPercent;

    final cardBg = isDark ? AppColors.darkPrimaryContainer : AppColors.emerald;
    final onCard = isDark ? AppColors.darkTextPrimary : Colors.white;
    final onCardMuted = isDark
        ? AppColors.darkTextSecondary
        : Colors.white.withValues(alpha: 0.82);
    final trackColor = isDark
        ? AppColors.tealSoft.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.22);
    final progressColor = isDark ? AppColors.tealSoft : AppColors.tealSoft;
    final borderColor = isDark
        ? AppColors.teal.withValues(alpha: 0.35)
        : Colors.transparent;

    final String summaryLine;
    if (total == 0) {
      summaryLine = 'No tasks scheduled for today';
    } else if (state.isAllComplete) {
      summaryLine = skipped > 0
          ? '$completed completed · $skipped skipped'
          : 'Every daily habit complete';
    } else if (skipped > 0) {
      summaryLine = '$completed completed · $skipped skipped';
    } else {
      final remaining = total - handled;
      summaryLine = '$remaining ${remaining == 1 ? 'task' : 'tasks'} remaining';
    }

    return Semantics(
      container: true,
      label: total == 0
          ? 'Today\'s progress: 0 of 0 tasks done, 0 percent'
          : 'Today\'s progress: $handled of $total tasks done, $percent percent',
      child: Container(
        key: const Key('dashboard_completion_ring_card'),
        padding: const EdgeInsets.all(AppSpacing.md + 4),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: AppColors.emerald.withValues(alpha: 0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TODAY\'S PROGRESS',
                    style: textTheme.labelSmall?.copyWith(
                      color: onCardMuted,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  Text(
                    '$handled / $total done',
                    key: const Key('completion_ring_count'),
                    style: textTheme.headlineMedium?.copyWith(
                      color: onCard,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    summaryLine,
                    style: textTheme.bodySmall?.copyWith(
                      color: onCardMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: 92,
              height: 92,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: ratio),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, animatedValue, _) {
                  final displayPercent = total == 0
                      ? 0
                      : (animatedValue * 100).round();
                  return CustomPaint(
                    painter: _CompletionRingPainter(
                      progress: animatedValue,
                      trackColor: trackColor,
                      progressColor: progressColor,
                      strokeWidth: 9,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$displayPercent%',
                            key: const Key('completion_ring_percent'),
                            style: textTheme.titleMedium?.copyWith(
                              color: onCard,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletionRingPainter extends CustomPainter {
  const _CompletionRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0) return;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = 2 * math.pi * clamped;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_CompletionRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
