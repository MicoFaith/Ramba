import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';
import '../widgets/ramba_logo.dart';

/// Brand splash while the app checks for a saved login.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RambaColors.splashBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.clamp(0.0, 430.0);
          // In the design the logo covers about 68% of the screen width, and
          // the login logo (scale 1.0) is 156 design pixels wide.
          final scale = 0.68 * width / 156;
          return Align(
            alignment: const Alignment(0, -0.235),
            child: RambaLogoHero(scale: scale, color: RambaColors.splashGreen),
          );
        },
      ),
    );
  }
}
