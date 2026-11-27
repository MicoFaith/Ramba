import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

enum LineIconType { mail, lock, eye, eyeOff, person, phone }

/// Thin outline icons used in the login and signup fields.
class LineIcon extends StatelessWidget {
  const LineIcon({
    super.key,
    required this.type,
    required this.scale,
    this.color = RambaColors.icon,
  });

  final LineIconType type;
  final double scale;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = switch (type) {
      LineIconType.mail => const Size(21, 16),
      LineIconType.lock => const Size(16, 20),
      LineIconType.eye => const Size(21, 14),
      LineIconType.eyeOff => const Size(21, 14),
      LineIconType.person => const Size(17, 18),
      LineIconType.phone => const Size(13, 20),
    };
    return CustomPaint(
      size: Size(size.width * scale, size.height * scale),
      painter: _LineIconPainter(type, color, scale),
    );
  }
}

class _LineIconPainter extends CustomPainter {
  _LineIconPainter(this.type, this.color, this.scale);

  final LineIconType type;
  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;
    final inset = stroke.strokeWidth / 2;

    switch (type) {
      case LineIconType.mail:
        canvas.drawRRect(
          RRect.fromLTRBR(inset, inset, w - inset, h - inset, Radius.circular(2.6 * scale)),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(inset + 1.2 * scale, inset + 1.5 * scale)
            ..lineTo(w / 2, h * 0.58)
            ..lineTo(w - inset - 1.2 * scale, inset + 1.5 * scale),
          stroke,
        );
      case LineIconType.lock:
        final bodyTop = h * 0.40;
        canvas.drawRRect(
          RRect.fromLTRBR(inset, bodyTop, w - inset, h - inset, Radius.circular(2.8 * scale)),
          stroke,
        );
        final shackleLeft = w * 0.22;
        final shackleRight = w * 0.78;
        canvas.drawPath(
          Path()
            ..moveTo(shackleLeft, bodyTop)
            ..lineTo(shackleLeft, h * 0.27)
            ..arcToPoint(
              Offset(shackleRight, h * 0.27),
              radius: Radius.circular((shackleRight - shackleLeft) / 2),
              clockwise: true,
            )
            ..lineTo(shackleRight, bodyTop),
          stroke,
        );
        canvas.drawCircle(
          Offset(w / 2, bodyTop + (h - bodyTop) * 0.5),
          1.0 * scale,
          fill,
        );
      case LineIconType.person:
        canvas.drawCircle(Offset(w / 2, h * 0.28), h * 0.22, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(inset, h - inset)
            ..cubicTo(inset, h * 0.62, w * 0.28, h * 0.56, w / 2, h * 0.56)
            ..cubicTo(w * 0.72, h * 0.56, w - inset, h * 0.62, w - inset, h - inset),
          stroke,
        );
      case LineIconType.phone:
        canvas.drawRRect(
          RRect.fromLTRBR(inset, inset, w - inset, h - inset, Radius.circular(2.8 * scale)),
          stroke,
        );
        canvas.drawLine(
          Offset(w * 0.36, h * 0.84),
          Offset(w * 0.64, h * 0.84),
          stroke,
        );
      case LineIconType.eye:
      case LineIconType.eyeOff:
        canvas.drawPath(
          Path()
            ..moveTo(inset, h / 2)
            ..quadraticBezierTo(w / 2, -h * 0.42, w - inset, h / 2)
            ..quadraticBezierTo(w / 2, h * 1.42, inset, h / 2)
            ..close(),
          stroke,
        );
        canvas.drawCircle(Offset(w / 2, h / 2), 3.4 * scale, stroke);
        if (type == LineIconType.eyeOff) {
          canvas.drawLine(
            Offset(w * 0.12, h * 0.95),
            Offset(w * 0.88, h * 0.05),
            stroke,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_LineIconPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.color != color ||
      oldDelegate.scale != scale;
}
