import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// A green circle that pops in, followed by a white check mark that draws
/// itself.
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({super.key, required this.size});

  final double size;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final circle = Curves.easeOutBack.transform(
          (_controller.value / 0.55).clamp(0.0, 1.0),
        );
        final check = Curves.easeOutCubic.transform(
          ((_controller.value - 0.45) / 0.55).clamp(0.0, 1.0),
        );
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _CheckPainter(circle: circle, check: check),
        );
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.circle, required this.check});

  final double circle;
  final double check;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;

    // Soft halo behind the circle.
    canvas.drawCircle(
      center,
      radius * (0.75 + 0.25 * circle),
      Paint()
        ..color = RambaColors.brandGreen.withValues(alpha: 0.12 * circle),
    );
    canvas.drawCircle(
      center,
      radius * 0.72 * circle,
      Paint()..color = RambaColors.brandGreen,
    );

    if (check <= 0) return;
    final w = size.width;
    final path = Path()
      ..moveTo(w * 0.33, w * 0.52)
      ..lineTo(w * 0.45, w * 0.64)
      ..lineTo(w * 0.67, w * 0.38);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * check),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.065
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.circle != circle || oldDelegate.check != check;
}
