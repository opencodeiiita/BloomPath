import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/widgets/app_state_variant.dart';

/// Original botanical vector illustrations for [AppStateVariant] states.
///
/// Drawn with Flutter [CustomPainter] primitives on a normalized 120×120 grid
/// so no external packages or binary assets are needed. Excluded from
/// semantics because the parent view provides the accessible title.
class StateIllustration extends StatelessWidget {
  const StateIllustration({super.key, required this.variant, this.size = 112});

  final AppStateVariant variant;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(Theme.of(context), variant);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _StateIllustrationPainter(
            variant: variant,
            palette: palette,
          ),
        ),
      ),
    );
  }
}

typedef _IllustrationPalette = ({
  Color backdrop,
  Color surface,
  Color primary,
  Color primaryFill,
  Color secondaryFill,
  Color stroke,
  Color accent,
  Color ground,
});

_IllustrationPalette _paletteFor(ThemeData theme, AppStateVariant variant) {
  final colorScheme = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  final semantic = resolveStateSemanticColors(theme);

  final primaryStroke = isDark ? AppColors.tealSoft : AppColors.emerald;
  final leafPrimary = isDark ? AppColors.teal : AppColors.emerald;
  final leafSecondary = colorScheme.primaryContainer;
  final surface = isDark
      ? colorScheme.surfaceContainer
      : colorScheme.surfaceContainerLowest;

  return switch (variant) {
    AppStateVariant.empty => (
      backdrop: colorScheme.primaryContainer,
      surface: surface,
      primary: primaryStroke,
      primaryFill: leafPrimary,
      secondaryFill: leafSecondary,
      stroke: primaryStroke,
      accent: colorScheme.secondary,
      ground: colorScheme.outline,
    ),
    AppStateVariant.offline => (
      backdrop: colorScheme.surfaceContainer,
      surface: surface,
      primary: primaryStroke,
      primaryFill: leafSecondary,
      secondaryFill: colorScheme.secondaryContainer,
      stroke: isDark ? AppColors.darkTextSecondary : AppColors.emerald,
      accent: isDark ? AppColors.tealSoft : colorScheme.onSurfaceVariant,
      ground: colorScheme.outline,
    ),
    AppStateVariant.quotaExceeded => (
      backdrop: semantic.warningBackground,
      surface: surface,
      primary: primaryStroke,
      primaryFill: leafSecondary,
      secondaryFill: semantic.warningBackground,
      stroke: primaryStroke,
      accent: semantic.warningIcon,
      ground: colorScheme.outline,
    ),
    AppStateVariant.error => (
      backdrop: colorScheme.errorContainer,
      surface: surface,
      primary: semantic.errorIcon,
      primaryFill: colorScheme.errorContainer,
      secondaryFill: colorScheme.errorContainer,
      stroke: semantic.errorIcon,
      accent: semantic.errorIcon,
      ground: colorScheme.outline,
    ),
  };
}

class _StateIllustrationPainter extends CustomPainter {
  const _StateIllustrationPainter({
    required this.variant,
    required this.palette,
  });

  static const double _grid = 120;
  static const double _strokeWidth = 2.4;
  static const double _detailStroke = 1.7;

  final AppStateVariant variant;
  final _IllustrationPalette palette;

  Paint _fill(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  Paint _outline(Color color, [double width = _strokeWidth]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _grid, size.height / _grid);

    switch (variant) {
      case AppStateVariant.empty:
        _paintEmpty(canvas);
      case AppStateVariant.offline:
        _paintOffline(canvas);
      case AppStateVariant.quotaExceeded:
        _paintQuotaExceeded(canvas);
      case AppStateVariant.error:
        _paintError(canvas);
    }

    canvas.restore();
  }

  void _paintBackdrop(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(center, radius, _fill(palette.backdrop));
  }

  void _paintGround(Canvas canvas, {double y = 94, double halfSpan = 36}) {
    canvas.drawLine(
      Offset(60 - halfSpan, y),
      Offset(60 + halfSpan, y),
      _outline(palette.ground.withValues(alpha: 0.7), _detailStroke),
    );
  }

  void _paintLeaf(
    Canvas canvas, {
    required Offset base,
    required double length,
    required double width,
    required double angle,
    required Color fillColor,
    required Color strokeColor,
  }) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(angle);

    final leaf = Path()
      ..moveTo(0, 0)
      ..cubicTo(
        -width,
        -length * 0.35,
        -width * 0.75,
        -length * 0.85,
        0,
        -length,
      )
      ..cubicTo(width * 0.75, -length * 0.85, width, -length * 0.35, 0, 0)
      ..close();

    canvas.drawPath(leaf, _fill(fillColor));
    canvas.drawPath(leaf, _outline(strokeColor, _detailStroke + 0.3));
    canvas.drawLine(
      const Offset(0, -3),
      Offset(0, -length * 0.74),
      _outline(strokeColor.withValues(alpha: 0.55), 1.25),
    );

    canvas.restore();
  }

  /// Sprout emerging from an open seed packet.
  void _paintEmpty(Canvas canvas) {
    _paintBackdrop(canvas, const Offset(60, 62), 43);
    _paintGround(canvas, y: 95, halfSpan: 34);

    canvas.drawCircle(
      const Offset(29, 43),
      2.6,
      _fill(palette.accent.withValues(alpha: 0.45)),
    );
    canvas.drawCircle(
      const Offset(90, 34),
      3.1,
      _fill(palette.primary.withValues(alpha: 0.25)),
    );
    canvas.drawCircle(
      const Offset(94, 46),
      1.8,
      _fill(palette.accent.withValues(alpha: 0.55)),
    );

    canvas.save();
    canvas.translate(60, 74);
    canvas.rotate(-0.06);
    canvas.translate(-60, -74);

    final pocketBack = Path()
      ..moveTo(39, 60)
      ..lineTo(44, 52)
      ..lineTo(76, 52)
      ..lineTo(81, 60)
      ..close();
    canvas.drawPath(pocketBack, _fill(palette.primary.withValues(alpha: 0.18)));
    canvas.drawPath(pocketBack, _outline(palette.stroke, _detailStroke));

    final openFlap = Path()
      ..moveTo(44, 52)
      ..lineTo(48, 45)
      ..quadraticBezierTo(60, 42, 72, 45)
      ..lineTo(76, 52)
      ..close();
    canvas.drawPath(openFlap, _fill(palette.surface));
    canvas.drawPath(openFlap, _outline(palette.stroke, _detailStroke));

    final stem = Path()
      ..moveTo(60, 60)
      ..quadraticBezierTo(58, 41, 61, 24);
    canvas.drawPath(stem, _outline(palette.stroke, _strokeWidth));

    _paintLeaf(
      canvas,
      base: const Offset(59, 39),
      length: 22,
      width: 9.2,
      angle: -0.98,
      fillColor: palette.primaryFill.withValues(alpha: 0.28),
      strokeColor: palette.stroke,
    );
    _paintLeaf(
      canvas,
      base: const Offset(60, 33),
      length: 23,
      width: 9.4,
      angle: 0.88,
      fillColor: palette.primaryFill.withValues(alpha: 0.48),
      strokeColor: palette.stroke,
    );
    canvas.drawCircle(const Offset(61, 22.5), 3, _fill(palette.primaryFill));
    canvas.drawCircle(
      const Offset(61, 22.5),
      3,
      _outline(palette.stroke, _detailStroke - 0.2),
    );

    final packetBody = Path()
      ..moveTo(39, 60)
      ..lineTo(81, 60)
      ..lineTo(83, 88)
      ..quadraticBezierTo(83, 94, 77, 94)
      ..lineTo(43, 94)
      ..quadraticBezierTo(37, 94, 37, 88)
      ..close();
    canvas.drawPath(packetBody, _fill(palette.surface));

    final labelBand = RRect.fromRectAndRadius(
      const Rect.fromLTWH(44, 70, 32, 15),
      const Radius.circular(4),
    );
    canvas.drawRRect(labelBand, _fill(palette.secondaryFill));

    for (final offset in const [
      Offset(52.5, 77.5),
      Offset(60, 76.5),
      Offset(67.5, 77.5),
    ]) {
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.rotate(offset.dx < 60 ? -0.35 : (offset.dx > 60 ? 0.35 : 0));
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 4.4, height: 6.8),
        _fill(palette.primary.withValues(alpha: 0.72)),
      );
      canvas.restore();
    }

    canvas.drawPath(packetBody, _outline(palette.stroke, _strokeWidth));
    canvas.restore();
  }

  /// Cloud above two leaves separated by intentionally split signal arcs.
  void _paintOffline(Canvas canvas) {
    _paintBackdrop(canvas, const Offset(60, 60), 44);
    _paintGround(canvas, y: 95, halfSpan: 34);

    final cloud = Path()
      ..moveTo(37, 51)
      ..cubicTo(28, 51, 26, 37, 37, 36)
      ..cubicTo(39, 24, 57, 21, 64, 30)
      ..cubicTo(71, 25, 84, 29, 84, 39)
      ..cubicTo(93, 40, 92, 51, 83, 51)
      ..close();
    canvas.drawPath(cloud, _fill(palette.surface));
    canvas.drawPath(cloud, _outline(palette.stroke, _strokeWidth));

    final arcPaint = _outline(palette.accent, _strokeWidth);
    const arcCenter = Offset(60, 82);

    final outerRect = Rect.fromCircle(center: arcCenter, radius: 24);
    canvas.drawArc(outerRect, -2.42, 0.56, false, arcPaint);
    canvas.drawArc(outerRect, -1.28, 0.56, false, arcPaint);

    final innerRect = Rect.fromCircle(center: arcCenter, radius: 15);
    canvas.drawArc(innerRect, -2.36, 0.44, false, arcPaint);
    canvas.drawArc(innerRect, -1.22, 0.44, false, arcPaint);

    canvas.drawCircle(
      const Offset(60, 77),
      2.6,
      _outline(palette.accent, _detailStroke),
    );

    _paintLeaf(
      canvas,
      base: const Offset(59, 94),
      length: 23,
      width: 9.2,
      angle: -1.04,
      fillColor: palette.primaryFill,
      strokeColor: palette.stroke,
    );
    _paintLeaf(
      canvas,
      base: const Offset(61, 94),
      length: 23,
      width: 9.2,
      angle: 1.04,
      fillColor: palette.secondaryFill,
      strokeColor: palette.stroke,
    );
  }

  /// Resting watering can spaced beside a waiting plant with a pause badge.
  void _paintQuotaExceeded(Canvas canvas) {
    _paintBackdrop(canvas, const Offset(60, 62), 43);
    _paintGround(canvas, y: 94, halfSpan: 42);

    canvas.drawCircle(const Offset(85, 37), 11, _fill(palette.surface));
    canvas.drawCircle(
      const Offset(85, 37),
      11,
      _outline(palette.accent, _detailStroke + 0.2),
    );
    final pausePaint = _outline(palette.accent, 2.3);
    canvas.drawLine(const Offset(82, 33), const Offset(82, 41), pausePaint);
    canvas.drawLine(const Offset(88, 33), const Offset(88, 41), pausePaint);

    // Offset can and plant in opposite directions to keep a clear dry air gap.
    canvas.save();
    canvas.translate(-4, 0);

    final handle = Path()
      ..moveTo(31, 68)
      ..cubicTo(15, 65, 15, 91, 31, 88);
    canvas.drawPath(handle, _outline(palette.stroke, _strokeWidth));

    final spout = Path()
      ..moveTo(57, 81)
      ..lineTo(72, 67)
      ..lineTo(74, 70)
      ..lineTo(59, 88)
      ..close();
    canvas.drawPath(spout, _fill(palette.surface));
    canvas.drawPath(spout, _outline(palette.stroke, _strokeWidth - 0.2));

    canvas.save();
    canvas.translate(73.5, 67);
    canvas.rotate(-math.pi / 4);
    final rose = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-2, -6, 6, 12),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(rose, _fill(palette.secondaryFill));
    canvas.drawRRect(rose, _outline(palette.stroke, _detailStroke + 0.2));
    canvas.restore();

    final canBody = Path()
      ..moveTo(32, 65)
      ..quadraticBezierTo(32, 61, 36, 61)
      ..lineTo(54, 61)
      ..quadraticBezierTo(58, 61, 58, 65)
      ..lineTo(60, 89)
      ..quadraticBezierTo(60, 94, 55, 94)
      ..lineTo(35, 94)
      ..quadraticBezierTo(30, 94, 30, 89)
      ..close();
    canvas.drawPath(canBody, _fill(palette.surface));

    final band = RRect.fromRectAndRadius(
      const Rect.fromLTWH(34, 73, 22, 9),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(band, _fill(palette.accent.withValues(alpha: 0.44)));
    canvas.drawPath(canBody, _outline(palette.stroke, _strokeWidth));

    canvas.drawArc(
      const Rect.fromLTWH(40, 56.5, 10, 8.5),
      math.pi,
      math.pi,
      false,
      _outline(palette.stroke, _detailStroke + 0.2),
    );
    canvas.restore();

    canvas.save();
    canvas.translate(4, 0);
    final stem = Path()
      ..moveTo(89, 94)
      ..quadraticBezierTo(88, 82, 90, 72);
    canvas.drawPath(stem, _outline(palette.stroke, _strokeWidth - 0.2));

    _paintLeaf(
      canvas,
      base: const Offset(89, 82),
      length: 16,
      width: 6.8,
      angle: -0.92,
      fillColor: palette.primaryFill,
      strokeColor: palette.stroke,
    );
    _paintLeaf(
      canvas,
      base: const Offset(90, 77),
      length: 15,
      width: 6.6,
      angle: 0.85,
      fillColor: palette.primaryFill,
      strokeColor: palette.stroke,
    );
    canvas.restore();
  }

  /// Minimal themed error outline medallion.
  void _paintError(Canvas canvas) {
    _paintBackdrop(canvas, const Offset(60, 60), 46);
    canvas.drawCircle(
      const Offset(60, 60),
      38,
      _outline(palette.accent.withValues(alpha: 0.35), _detailStroke),
    );
    canvas.drawCircle(const Offset(60, 60), 29, _fill(palette.surface));
    canvas.drawCircle(
      const Offset(60, 60),
      29,
      _outline(palette.accent, _strokeWidth + 0.4),
    );
    canvas.drawLine(
      const Offset(60, 45),
      const Offset(60, 62),
      _outline(palette.accent, 3.8),
    );
    canvas.drawCircle(const Offset(60, 71), 2.5, _fill(palette.accent));
  }

  @override
  bool shouldRepaint(_StateIllustrationPainter oldDelegate) {
    return variant != oldDelegate.variant || palette != oldDelegate.palette;
  }
}
