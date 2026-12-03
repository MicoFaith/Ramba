import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// A soft, slowly drifting background: ivory, mint and forest washes that melt
/// into each other for a premium storefront feel.
///
/// It stands still when the phone's "reduce motion" setting is on.
class LiquidBackground extends StatefulWidget {
  const LiquidBackground({super.key, required this.child});

  final Widget child;

  @override
  State<LiquidBackground> createState() => _LiquidBackgroundState();
}

class _LiquidBackgroundState extends State<LiquidBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 42),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: _LiquidPainter(_controller)),
        ),
        widget.child,
      ],
    );
  }
}

class _Blob {
  const _Blob(this.color, this.x, this.y, this.radius, this.speed, this.phase);

  final Color color;
  final double x;
  final double y;
  final double radius;
  final double speed;
  final double phase;
}

class _LiquidPainter extends CustomPainter {
  _LiquidPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  static const _blobs = [
    _Blob(Color(0x55156B3C), 0.06, 0.06, 0.98, 1, 0.0),
    _Blob(Color(0x77E8D7B8), 0.94, 0.18, 0.90, 1, 0.28),
    _Blob(Color(0x66A8D4BC), 0.02, 0.58, 1.00, 2, 0.55),
    _Blob(Color(0x55E8C8A0), 0.96, 0.82, 0.82, 1, 0.18),
    _Blob(Color(0x442A8554), 0.50, 1.08, 0.88, 2, 0.72),
    _Blob(Color(0x44DEEBE4), 0.52, 0.36, 0.72, 1, 0.42),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF8F5F0),
            Color(0xFFEFF5F1),
            Color(0xFFE7F0EA),
          ],
          stops: [0.0, 0.52, 1.0],
        ).createShader(rect),
    );

    final t = animation.value * 2 * math.pi;
    for (final blob in _blobs) {
      final dx = math.sin(t * blob.speed + blob.phase * 2 * math.pi) * 0.08;
      final dy = math.cos(t * blob.speed + blob.phase * 2 * math.pi) * 0.05;
      final centre = Offset(
        (blob.x + dx) * size.width,
        (blob.y + dy) * size.height,
      );
      final radius = blob.radius * size.width;
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [blob.color, blob.color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * 0.3),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            RambaColors.fog.withValues(alpha: 0.55),
            RambaColors.fog.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.3)),
    );
  }

  @override
  bool shouldRepaint(_LiquidPainter oldDelegate) => false;
}
