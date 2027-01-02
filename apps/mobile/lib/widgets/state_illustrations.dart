part of 'empty_state_view.dart';

/// Original artwork on a shared 152 × 152 canvas. Scale the canvas once so
/// vein widths, curves and small details stay in proportion in compact views.
class _StatePainter extends CustomPainter {
  const _StatePainter(this.variant, this.colors);

  static const extent = 152.0;

  final EmptyStateVariant variant;
  final ColorScheme colors;

  bool get _dark => colors.brightness == Brightness.dark;
  Color get _stem => colors.onPrimaryContainer;
  Color get _leaf => _dark ? AppColors.teal : AppColors.emeraldHover;
  Color get _mint => _dark ? AppColors.tealSoft : AppColors.teal;
  Color get _amber => _dark ? AppColors.warningDark : AppColors.warning;

  Paint _fill(Color color) => Paint()..color = color;

  Paint _stroke(Color color, double width) => _fill(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final side = size.shortestSide;
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / extent);
    final (wash, accent) = switch (variant) {
      EmptyStateVariant.empty => (colors.primaryContainer, _mint),
      EmptyStateVariant.offline || EmptyStateVariant.quotaExceeded => (
        _dark
            ? AppColors.warningContainerDark
            : AppColors.warningContainerLight,
        _amber,
      ),
      EmptyStateVariant.error => (colors.errorContainer, colors.error),
    };

    if (variant == EmptyStateVariant.error) {
      final petal = Path()
        ..moveTo(24, 47)
        ..cubicTo(39, 12, 96, 3, 121, 39)
        ..cubicTo(147, 75, 132, 113, 93, 131)
        ..cubicTo(49, 150, 4, 97, 24, 47);
      canvas.drawPath(petal, _fill(wash));
    } else {
      canvas.drawCircle(const Offset(76, 76), 58, _fill(wash));
      canvas.drawCircle(
        const Offset(76, 76),
        66,
        _stroke(accent.withValues(alpha: 0.24), 1.5),
      );
    }

    // Pollen and a glint of light at the edge of the halo.
    canvas.drawCircle(const Offset(16, 56), 3, _fill(_mint));
    canvas.drawCircle(const Offset(126, 32), 2.5, _fill(accent));
    canvas.drawCircle(const Offset(36, 126), 2, _fill(accent));
    canvas.drawPath(
      Path()
        ..moveTo(39, 18)
        ..quadraticBezierTo(40, 26, 46, 27)
        ..quadraticBezierTo(40, 28, 39, 36)
        ..quadraticBezierTo(38, 28, 32, 27)
        ..quadraticBezierTo(38, 26, 39, 18),
      _fill(_amber),
    );

    switch (variant) {
      case EmptyStateVariant.empty:
        _seedling(canvas);
      case EmptyStateVariant.offline:
        _cloud(canvas);
      case EmptyStateVariant.quotaExceeded:
        _hourglass(canvas);
      case EmptyStateVariant.error:
        _brokenStem(canvas);
    }
    canvas.restore();
  }

  /// A leaf grows from [base] towards [tip] with a shaded fold and midrib.
  void _drawLeaf(Canvas canvas, Offset base, Offset tip, Color color) {
    final axis = tip - base;
    final length = axis.distance;
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(axis.direction);
    canvas.scale(length, length);
    canvas.drawPath(
      Path()
        ..cubicTo(0.08, -0.36, 0.54, -0.39, 1, 0)
        ..cubicTo(0.61, 0.27, 0.17, 0.36, 0, 0),
      _fill(color),
    );
    canvas.drawPath(
      Path()
        ..quadraticBezierTo(0.47, -0.13, 1, 0)
        ..cubicTo(0.61, 0.27, 0.17, 0.36, 0, 0),
      _fill(AppColors.emerald.withValues(alpha: 0.32)),
    );
    canvas.drawPath(
      Path()..quadraticBezierTo(0.32, -0.09, 0.72, -0.05),
      _stroke(AppColors.cream.withValues(alpha: 0.75), 0.036),
    );
    canvas.restore();
  }

  void _seedling(Canvas canvas) {
    canvas.drawOval(
      const Rect.fromLTWH(40, 120, 72, 9),
      _fill(_stem.withValues(alpha: 0.16)),
    );
    final pot = Path()
      ..moveTo(49, 90)
      ..lineTo(103, 90)
      ..lineTo(97, 117)
      ..quadraticBezierTo(96, 124, 88, 124)
      ..lineTo(64, 124)
      ..quadraticBezierTo(56, 124, 55, 117)
      ..close();
    canvas.drawPath(pot, _fill(_leaf));
    canvas.drawPath(
      Path()
        ..moveTo(52, 98)
        ..lineTo(100, 98)
        ..quadraticBezierTo(90, 112, 55, 115)
        ..close(),
      _fill(_mint.withValues(alpha: 0.36)),
    );
    final rim = RRect.fromLTRBR(45, 84, 107, 98, const Radius.circular(5));
    canvas.drawRRect(rim, _fill(Color.lerp(_amber, colors.error, 0.34)!));
    canvas.drawLine(
      const Offset(52, 89),
      const Offset(68, 89),
      _stroke(AppColors.cream.withValues(alpha: 0.6), 2),
    );
    final stem = Path()
      ..moveTo(76, 82)
      ..quadraticBezierTo(74, 63, 88, 48)
      ..moveTo(77, 73)
      ..lineTo(64, 62);
    canvas.drawPath(stem, _stroke(_stem, 4));
    _drawLeaf(canvas, const Offset(71, 68), const Offset(28, 42), _leaf);
    _drawLeaf(canvas, const Offset(80, 59), const Offset(116, 25), _mint);
    canvas.drawCircle(const Offset(122, 72), 3, _fill(_amber));
  }

  void _cloud(Canvas canvas) {
    _drawLeaf(canvas, const Offset(64, 112), const Offset(20, 89), _mint);
    _drawLeaf(canvas, const Offset(85, 118), const Offset(135, 85), _leaf);
    _drawLeaf(canvas, const Offset(85, 118), const Offset(124, 118), _mint);
    final cloud = Path()
      ..moveTo(49, 103)
      ..cubicTo(23, 103, 23, 67, 46, 67)
      ..cubicTo(52, 32, 100, 32, 106, 67)
      ..cubicTo(133, 68, 131, 103, 105, 103)
      ..close();
    canvas.drawPath(
      cloud.shift(const Offset(0, 6)),
      _fill(AppColors.teal.withValues(alpha: 0.36)),
    );
    canvas.drawPath(
      cloud,
      _fill(_dark ? AppColors.slateSurface : AppColors.lightCard),
    );
    canvas.drawPath(cloud, _stroke(_stem, 2.5));

    // Leave a gap in both bands along the diagonal disconnect mark.
    final signal = Path()
      ..moveTo(51, 69)
      ..quadraticBezierTo(57, 64, 63, 62)
      ..moveTo(75, 60)
      ..quadraticBezierTo(91, 60, 101, 69)
      ..moveTo(60, 79)
      ..quadraticBezierTo(66, 74, 73, 73)
      ..moveTo(86, 75)
      ..lineTo(92, 79)
      ..moveTo(62, 52)
      ..lineTo(92, 89);
    canvas.drawPath(signal, _stroke(_amber, 4));
    canvas.drawCircle(const Offset(76, 88), 4, _fill(_amber));
  }

  void _hourglass(Canvas canvas) {
    canvas.drawCircle(const Offset(109, 48), 17, _fill(_amber));
    final rays = Path()
      ..moveTo(108, 21)
      ..lineTo(108, 26)
      ..moveTo(130, 46)
      ..lineTo(136, 46)
      ..moveTo(128, 58)
      ..lineTo(132, 61);
    canvas.drawPath(rays, _stroke(_amber, 2.5));
    _drawLeaf(canvas, const Offset(54, 117), const Offset(29, 66), _leaf);
    _drawLeaf(canvas, const Offset(54, 117), const Offset(16, 104), _mint);
    _drawLeaf(canvas, const Offset(94, 117), const Offset(131, 81), _mint);

    final glass = Path()
      ..moveTo(52, 41)
      ..lineTo(100, 41)
      ..cubicTo(100, 66, 82, 68, 82, 76)
      ..cubicTo(82, 84, 100, 86, 100, 111)
      ..lineTo(52, 111)
      ..cubicTo(52, 86, 70, 84, 70, 76)
      ..cubicTo(70, 68, 52, 66, 52, 41);
    canvas.drawPath(
      glass,
      _fill(_dark ? AppColors.slateSurface : AppColors.lightCard),
    );
    canvas.drawPath(glass, _stroke(_stem, 2.5));
    final sand = Path()
      ..moveTo(59, 55)
      ..quadraticBezierTo(75, 59, 93, 54)
      ..cubicTo(87, 65, 81, 66, 76, 74)
      ..quadraticBezierTo(64, 64, 59, 55)
      ..moveTo(57, 108)
      ..quadraticBezierTo(76, 85, 95, 108);
    canvas.drawPath(sand, _fill(_amber));
    canvas.drawCircle(const Offset(76, 80), 2, _fill(_amber));
    canvas.drawCircle(const Offset(76, 89), 1.5, _fill(_amber));
    final frame = _stroke(_stem, 8);
    canvas.drawLine(const Offset(48, 38), const Offset(104, 38), frame);
    canvas.drawLine(const Offset(48, 114), const Offset(104, 114), frame);
  }

  void _brokenStem(Canvas canvas) {
    final stem = Path()
      ..moveTo(66, 124)
      ..quadraticBezierTo(78, 100, 70, 89)
      ..moveTo(71, 108)
      ..lineTo(85, 101)
      ..moveTo(83, 69)
      ..quadraticBezierTo(81, 54, 93, 46);
    canvas.drawPath(stem, _stroke(_stem, 4));
    _drawLeaf(canvas, const Offset(83, 57), const Offset(126, 78), _leaf);
    _drawLeaf(canvas, const Offset(75, 106), const Offset(112, 98), _mint);
    _drawLeaf(canvas, const Offset(72, 103), const Offset(30, 70), _leaf);
    final breakMarks = Path()
      ..moveTo(61, 58)
      ..lineTo(66, 68)
      ..moveTo(49, 66)
      ..lineTo(55, 70)
      ..moveTo(85, 86)
      ..lineTo(96, 86);
    canvas.drawPath(breakMarks, _stroke(colors.error, 3.5));
  }

  @override
  bool shouldRepaint(_StatePainter oldDelegate) =>
      variant != oldDelegate.variant || colors != oldDelegate.colors;
}
