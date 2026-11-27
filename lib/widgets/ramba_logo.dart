import 'package:material_ui/material_ui.dart';

import 'ramba_logo_data.dart';

/// The Ramba logo: a rising arrow above the "Ramba" wordmark.
///
/// The shape is the outline traced from the approved design, so the lettering
/// matches it exactly. [scale] 1.0 matches the login design.
class RambaLogo extends StatelessWidget {
  const RambaLogo({super.key, required this.scale, required this.color});

  final double scale;
  final Color color;

  /// Logo height at scale 1.0, in design pixels.
  static const double designHeight = kLogoHeight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(kLogoWidth * scale, kLogoHeight * scale),
      painter: _LogoPainter(color),
    );
  }
}

/// The logo wrapped so it glides between screens (and changes colour on the
/// way, from the splash green to the brand green).
class RambaLogoHero extends StatelessWidget {
  const RambaLogoHero({super.key, required this.scale, required this.color});

  final double scale;
  final Color color;

  static const _tag = 'ramba-logo';

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: _tag,
      flightShuttleBuilder: (context, animation, direction, fromContext, toContext) {
        final from = _logoOf(fromContext);
        final to = _logoOf(toContext);
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(animation.value);
            final colour = Color.lerp(from.color, to.color, t) ?? to.color;
            return LayoutBuilder(
              builder: (context, constraints) => RambaLogo(
                scale: constraints.maxWidth / kLogoWidth,
                color: colour,
              ),
            );
          },
        );
      },
      child: RambaLogo(scale: scale, color: color),
    );
  }

  static RambaLogo _logoOf(BuildContext heroContext) {
    final hero = heroContext.widget as Hero;
    return hero.child as RambaLogo;
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.color);

  final Color color;

  static final Path _path = _buildPath();

  static Path _buildPath() {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final contour in kLogoContours) {
      path.moveTo(contour[0], contour[1]);
      for (var i = 2; i < contour.length; i += 2) {
        path.lineTo(contour[i], contour[i + 1]);
      }
      path.close();
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / kLogoWidth, size.height / kLogoHeight);
    canvas.drawPath(
      _path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => oldDelegate.color != color;
}

/// The compact logo used on the home screen: the same wordmark with a smaller
/// arrow tucked into the top-right corner.
///
/// [scale] is in home-design units (1.0 is a 323 pixel wide phone).
class RambaHomeLogo extends StatelessWidget {
  const RambaHomeLogo({super.key, required this.scale, required this.color});

  final double scale;
  final Color color;

  static const double designWidth = 138;
  static const double designHeight = 53;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ramba',
      image: true,
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size(designWidth * scale, designHeight * scale),
          painter: _HomeLogoPainter(color),
        ),
      ),
    );
  }
}

class _HomeLogoPainter extends CustomPainter {
  _HomeLogoPainter(this.color);

  final Color color;

  // Contour 0 of the traced logo is the arrow, the rest spell "Ramba".
  static const double _wordmarkScale = 0.885;
  static const double _arrowScale = 0.61;
  static const double _wordmarkTop = 22;
  static const double _arrowLeft = 104;

  static Path _pathOf(Iterable<List<double>> contours) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final contour in contours) {
      path.moveTo(contour[0], contour[1]);
      for (var i = 2; i < contour.length; i += 2) {
        path.lineTo(contour[i], contour[i + 1]);
      }
      path.close();
    }
    return path;
  }

  static final Path _arrow = _pathOf([kLogoContours.first]);
  static final Path _wordmark = _pathOf(kLogoContours.skip(1));

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / RambaHomeLogo.designWidth;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.save();
    canvas.scale(unit);
    canvas.save();
    canvas.translate(0, _wordmarkTop);
    canvas.scale(_wordmarkScale);
    canvas.translate(0, -47.4);
    canvas.drawPath(_wordmark, paint);
    canvas.restore();

    canvas.translate(_arrowLeft, 0);
    canvas.scale(_arrowScale);
    canvas.translate(-50.4, 0);
    canvas.drawPath(_arrow, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HomeLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}