import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../services/auth_service.dart';
import '../theme/ramba_theme.dart';
import '../widgets/ramba_logo.dart';
import 'home_shell.dart';
import 'login_screen.dart';

/// First screen shown when the app opens. Moves on to the login screen, and
/// the logo glides up to its place there.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _showFor = Duration(milliseconds: 2400);

  Timer? _timer;
  late final Future<bool> _restored;

  @override
  void initState() {
    super.initState();
    // Check the saved login while the logo is showing.
    _restored = authService.restoreSession().catchError((_) => false);
    _timer = Timer(_showFor, _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _next() async {
    final loggedIn = await _restored;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      rambaRoute<void>(loggedIn ? const HomeShell() : const LoginScreen()),
    );
  }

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
