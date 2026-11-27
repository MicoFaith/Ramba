import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A soft, slowly drifting background: pale colour blobs that melt into each
/// other, like the backdrops on modern shopping sites.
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
    duration: const Duration(seconds: 36),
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

  /// Resting centre as a fraction of the screen.
  final double x;
  final double y;

  /// Radius as a fraction of the screen width.
  final double radius;
  final double speed;
  final double phase;
}

class _LiquidPainter extends CustomPainter {
  _LiquidPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  static const _blobs = [
    _Blob(Color(0x55268243), 0.15, 0.12, 0.85, 1, 0.0),
    _Blob(Color(0x66EBD9BC), 0.88, 0.30, 0.80, 1, 0.33),
    _Blob(Color(0x55A9D8C0), 0.10, 0.62, 0.90, 2, 0.6),
    _Blob(Color(0x55F3CFA6), 0.90, 0.88, 0.85, 1, 0.15),
    _Blob(Color(0x44268243), 0.55, 1.00, 0.70, 2, 0.8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF3F5F0), Color(0xFFE6EBE4)],
        ).createShader(rect),
    );

    final t = animation.value * 2 * math.pi;
    for (final blob in _blobs) {
      final dx = math.sin(t * blob.speed + blob.phase * 2 * math.pi) * 0.10;
      final dy = math.cos(t * blob.speed + blob.phase * 2 * math.pi) * 0.06;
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
  }

  @override
  bool shouldRepaint(_LiquidPainter oldDelegate) => false;
}
