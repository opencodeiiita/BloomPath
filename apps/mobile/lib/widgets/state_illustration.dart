part of 'empty_state_view.dart';

class _StateIllustration extends StatelessWidget {
  const _StateIllustration({required this.kind});
  final StateKind kind;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 224,
      child: AspectRatio(
        aspectRatio: 224 / 152,
        child: CustomPaint(
          painter: _Garden(kind, Theme.of(context).colorScheme),
        ),
      ),
    ),
  );
}

// Draw in a shared 224 × 152 artboard. The scene is decorative, so
// the heading alone communicates the state to screen readers.
class _Garden extends CustomPainter {
  const _Garden(this.kind, this.colors);
  final StateKind kind;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 224);
    final ink = colors.onPrimaryContainer;
    const sun = AppColors.warningDark;
    Paint fill(Color c) => Paint()..color = c;
    final stroke = fill(ink)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    void disc(double x, double y, double r, Color c) =>
        canvas.drawCircle(Offset(x, y), r, fill(c));
    void bar(double x, double y, double w, double h, Color c) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            const Radius.circular(5),
          ),
          fill(c),
        );
    void leaf(double x, double y, double direction, Color c) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(direction, 1);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(2, -25, 32, -24)
          ..quadraticBezierTo(28, 3, 0, 0),
        fill(c),
      );
      canvas.restore();
    }

    disc(112, 76, 70, colors.primaryContainer);
    disc(165, 34, 13, sun);
    canvas.drawOval(
      const Rect.fromLTWH(23, 125, 178, 17),
      fill(colors.secondaryContainer),
    );
    for (final x in [49.0, 175.0]) {
      final d = x < 112 ? -1.0 : 1.0;
      leaf(x, 131, d, AppColors.teal);
      leaf(x, 131, -d, ink);
      disc(x, 92, 3, sun);
      disc(x - 13 * d, 46, 3, ink);
    }
    switch (kind) {
      case StateKind.empty:
        canvas.drawPath(
          Path()
            ..moveTo(112, 94)
            ..quadraticBezierTo(105, 63, 118, 39),
          stroke,
        );
        leaf(112, 73, -1, ink);
        leaf(113, 56, 1, AppColors.teal);
        canvas.drawPath(
          Path()
            ..moveTo(81, 91)
            ..lineTo(143, 91)
            ..lineTo(135, 130)
            ..lineTo(89, 130)
            ..close(),
          fill(AppColors.teal),
        );
        bar(76, 84, 72, 12, ink);
        disc(112, 112, 6, AppColors.cream);
      case StateKind.offline:
        for (final point in [
          const Offset(85, 74),
          const Offset(111, 60),
          const Offset(139, 74),
        ]) {
          disc(point.dx, point.dy, point.dy == 60 ? 30 : 21, ink);
        }
        bar(84, 69, 56, 26, ink);
        for (final x in [89.0, 111.0, 133.0]) {
          canvas.drawLine(
            Offset(x, 105),
            Offset(x - 5, 115),
            stroke..color = AppColors.teal,
          );
        }
        canvas.drawLine(
          const Offset(81, 98),
          const Offset(143, 32),
          stroke
            ..strokeWidth = 10
            ..color = colors.primaryContainer,
        );
        canvas.drawLine(
          const Offset(81, 98),
          const Offset(143, 32),
          stroke
            ..strokeWidth = 4
            ..color = ink,
        );
      case StateKind.quota:
        final glass = Path()
          ..moveTo(83, 40)
          ..cubicTo(83, 81, 141, 78, 141, 120)
          ..lineTo(83, 120)
          ..cubicTo(83, 78, 141, 81, 141, 40)
          ..close();
        canvas.drawPath(glass, fill(colors.surfaceContainerLowest));
        canvas.drawPath(glass, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(93, 118)
            ..quadraticBezierTo(112, 89, 131, 118)
            ..close(),
          fill(sun),
        );
        bar(78, 34, 68, 8, ink);
        bar(78, 118, 68, 8, ink);
        disc(112, 92, 3, sun);
        disc(112, 64, 6, sun);
      case StateKind.error:
        canvas.drawArc(
          const Rect.fromLTWH(75, 41, 74, 74),
          -1.5,
          5,
          false,
          stroke,
        );
        leaf(111, 42, 1, AppColors.teal);
        bar(109, 60, 6, 24, ink);
        disc(112, 94, 4, ink);
    }
  }

  @override
  bool shouldRepaint(_Garden oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.colors != colors;
}
