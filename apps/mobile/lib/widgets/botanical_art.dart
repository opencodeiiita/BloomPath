part of 'empty_state_view.dart';

/// Drawn in a 200 x 148 coordinate space. The text below conveys the state.
class _BotanicalArt extends CustomPainter {
  const _BotanicalArt(this.state, this.colors);

  final EmptyState state;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200, size.height / 148);
    final ink = colors.onPrimaryContainer;
    final green = colors.primary;
    final mint = Color.lerp(colors.primaryContainer, green, .48)!;
    final line = Paint()
      ..color = ink
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(
      const Offset(100, 75),
      65,
      Paint()..color = colors.primaryContainer,
    );
    canvas.drawOval(
      const Rect.fromLTWH(36, 124, 128, 11),
      Paint()..color = mint.withValues(alpha: .38),
    );

    void leaf(double x, double y, double angle, double scale, Color color) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.scale(scale);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-10, -34, 40, -35)
          ..quadraticBezierTo(38, 6, 0, 0),
        Paint()..color = color,
      );
      canvas.drawLine(
        Offset.zero,
        const Offset(25, -22),
        Paint()
          ..color = colors.primaryContainer
          ..strokeWidth = 1.6,
      );
      canvas.restore();
    }

    void sprout(double x, double y) {
      canvas.drawLine(Offset(x, y), Offset(x, y - 42), line);
      leaf(x, y - 31, -2, .78, mint);
      leaf(x, y - 41, -.05, .8, green);
      leaf(x, y - 15, .28, .63, ink);
    }

    switch (state) {
      case EmptyState.empty:
        sprout(100, 103);
        canvas.drawPath(
          Path()
            ..moveTo(74, 95)
            ..lineTo(126, 95)
            ..lineTo(119, 128)
            ..lineTo(81, 128)
            ..close(),
          Paint()..color = mint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(70, 91, 60, 10),
            const Radius.circular(4),
          ),
          Paint()..color = ink,
        );
      case EmptyState.offline:
        sprout(76, 127);
        sprout(128, 127);
        for (final radius in [15.0, 26.0]) {
          canvas.drawArc(
            Rect.fromCircle(center: const Offset(101, 55), radius: radius),
            -2.33,
            1.52,
            false,
            line,
          );
        }
        canvas.drawCircle(const Offset(101, 51), 3, Paint()..color = ink);
        canvas.drawLine(
          const Offset(83, 25),
          const Offset(117, 58),
          Paint()
            ..color = colors.primaryContainer
            ..strokeWidth = 8,
        );
        canvas.drawLine(const Offset(83, 25), const Offset(117, 58), line);
      case EmptyState.quotaExceeded:
        canvas.drawCircle(const Offset(99, 68), 39, line);
        canvas.drawPath(
          Path()
            ..moveTo(99, 44)
            ..lineTo(99, 68)
            ..lineTo(114, 77),
          line,
        );
        leaf(102, 126, -2.24, 1.04, green);
        leaf(105, 126, .2, .91, mint);
        leaf(139, 110, -.3, .58, green);
      case EmptyState.error:
        canvas.drawPath(
          Path()
            ..moveTo(87, 128)
            ..quadraticBezierTo(109, 78, 75, 52),
          line,
        );
        leaf(96, 89, -.36, 1, green);
        leaf(94, 105, -2, .87, mint);
        leaf(76, 53, -3.45, .63, green);
        canvas.drawCircle(const Offset(132, 42), 16, Paint()..color = ink);
        final mark = Paint()
          ..color = colors.primaryContainer
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(132, 34), const Offset(132, 43), mark);
        canvas.drawCircle(const Offset(132, 49), 1.7, mark);
    }
    for (final point in const [
      Offset(33, 76),
      Offset(153, 24),
      Offset(171, 91),
    ]) {
      canvas.drawLine(
        point - const Offset(4, 0),
        point + const Offset(4, 0),
        line,
      );
      canvas.drawLine(
        point - const Offset(0, 4),
        point + const Offset(0, 4),
        line,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BotanicalArt oldDelegate) =>
      oldDelegate.state != state || oldDelegate.colors != colors;
}
