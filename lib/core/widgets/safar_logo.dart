import 'package:flutter/material.dart';

/// Transparent mountain-route mark, drawn natively so it stays crisp at any size.
class SafarBrandMark extends StatelessWidget {
  const SafarBrandMark({
    super.key,
    this.size = 48,
    this.color = const Color(0xFF0B3F46),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Safar logo',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _SafarMarkPainter(color)),
    ),
  );
}

/// Transparent circular frame around the mountain-route mark.
class SafarBrandCircle extends StatelessWidget {
  const SafarBrandCircle({
    super.key,
    this.size = 96,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color.withValues(alpha: .72), width: 1.5),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SafarBrandMark(size: size * .67, color: color),
        Text(
          'Safar',
          style: TextStyle(
            color: color,
            fontSize: size * .17,
            height: 1,
            fontWeight: FontWeight.w900,
            letterSpacing: -.3,
          ),
        ),
      ],
    ),
  );
}

/// Logo and app name for app bars and compact brand headers.
class SafarLogo extends StatelessWidget {
  const SafarLogo({super.key, this.height = 40, this.light = false});

  final double height;
  final bool light;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Safar',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SafarBrandMark(
          size: height,
          color: light ? Colors.white : const Color(0xFF0B3F46),
        ),
        const SizedBox(width: 8),
        Text(
          'Safar',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: light ? Colors.white : null,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
          ),
        ),
      ],
    ),
  );
}

class _SafarMarkPainter extends CustomPainter {
  const _SafarMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 100;
    canvas.save();
    canvas.translate(
      (size.width - 100 * scale) / 2,
      (size.height - 100 * scale) / 2,
    );
    canvas.scale(scale);
    final mountains = Path()
      ..moveTo(8, 73)
      ..lineTo(37, 37)
      ..lineTo(51, 54)
      ..lineTo(66, 32)
      ..lineTo(92, 73);
    canvas.drawPath(
      mountains,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final lowerRidge = Path()
      ..moveTo(18, 73)
      ..cubicTo(37, 63, 55, 66, 78, 73);
    canvas.drawPath(
      lowerRidge,
      Paint()
        ..color = const Color(0xFF58D4C5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    final trail = Path()
      ..moveTo(12, 88)
      ..cubicTo(34, 77, 51, 91, 72, 75)
      ..cubicTo(84, 66, 88, 51, 79, 40);
    canvas.drawPath(
      trail,
      Paint()
        ..color = const Color(0xFFFF8A3D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.3
        ..strokeCap = StrokeCap.round,
    );
    final pin = Path()
      ..moveTo(79, 38)
      ..cubicTo(72, 29, 76, 18, 85, 18)
      ..cubicTo(95, 18, 98, 29, 91, 38)
      ..lineTo(85, 46)
      ..close();
    canvas.drawPath(pin, Paint()..color = const Color(0xFFFF8A3D));
    canvas.drawCircle(const Offset(85, 28), 3.2, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SafarMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}
