import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// The shopping bag and soft wave lines at the bottom of the login screen.
///
/// Drawn in design units (a 313 wide screen) and scaled by [scale]; the bag
/// is cut off by the bottom edge of the screen.
class LoginBackdrop extends StatelessWidget {
  const LoginBackdrop({super.key, required this.scale});

  final double scale;

  /// Height of the artwork in design units, measured from the bag handle.
  static const double designHeight = 106;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRect(
        child: SizedBox(
          width: double.infinity,
          height: designHeight * scale,
          child: CustomPaint(painter: _BackdropPainter(scale)),
        ),
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.scale);

  final double scale;

  // The artwork's top edge sits at y = 550 in the 656 high design.
  static const double _top = 550;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    canvas.translate(0, -_top);

    final designWidth = size.width / scale;

    _paintWaves(canvas, designWidth);
    _paintBag(canvas, designWidth);

    canvas.restore();
  }

  void _paintWaves(Canvas canvas, double width) {
    final paint = Paint()
      ..color = RambaColors.waveLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = true;

    const lines = 9;
    const spacing = 6.4;
    const amplitude = 17.0;
    final period = width * 0.88;
    final peakX = width * 0.105;

    for (var i = 0; i < lines; i++) {
      final path = Path();
      for (var x = 0.0; x <= width; x += 3) {
        final phase = 2 * math.pi * (x - peakX) / period;
        final y = 597 + i * spacing + amplitude * (1 - math.cos(phase)) / 2;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  void _paintBag(Canvas canvas, double width) {
    final paint = Paint()
      ..color = RambaColors.bagLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = RambaColors.bagLine
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final cx = width / 2 + 1.5;
    const handleRadius = 16.5;
    const handleTop = 552.0;
    const bodyTop = 578.0;
    const dotY = 588.0;
    const bottom = 700.0;

    // Handle.
    final centerY = handleTop + handleRadius;
    canvas.drawPath(
      Path()
        ..moveTo(cx - handleRadius, dotY)
        ..lineTo(cx - handleRadius, centerY)
        ..arcToPoint(
          Offset(cx + handleRadius, centerY),
          radius: const Radius.circular(handleRadius),
          clockwise: true,
        )
        ..lineTo(cx + handleRadius, dotY),
      paint,
    );
    canvas.drawCircle(Offset(cx - handleRadius, dotY), 2.2, fill);
    canvas.drawCircle(Offset(cx + handleRadius, dotY), 2.2, fill);

    // Body: a top edge and two sides that widen slightly.
    canvas.drawPath(
      Path()
        ..moveTo(cx - 31.5, bodyTop)
        ..lineTo(cx + 31.5, bodyTop)
        ..moveTo(cx - 31.5, bodyTop)
        ..lineTo(cx - 35.5, bottom)
        ..moveTo(cx + 31.5, bodyTop)
        ..lineTo(cx + 35.5, bottom),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.scale != scale;
}
