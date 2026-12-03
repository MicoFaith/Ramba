import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../state/session.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

/// Decides the first real screen after launch:
/// - still checking the saved login → splash
/// - logged out → [LoginScreen]
/// - logged in → [HomeShell]
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final started = DateTime.now();
    var loggedIn = false;
    try {
      loggedIn = await authService.restoreSession();
    } on Object {
      loggedIn = false;
    }
    // Keep a short brand moment. Logged-out launches skip the long splash so
    // login is the first page people actually use.
    final minShow = loggedIn
        ? const Duration(milliseconds: 1800)
        : const Duration(milliseconds: 500);
    final left = minShow - DateTime.now().difference(started);
    if (left > Duration.zero) {
      await Future<void>.delayed(left);
    }
    if (!mounted) return;
    setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SplashScreen();
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        if (session.signedIn) return const HomeShell();
        return const LoginScreen();
      },
    );
  }
}
