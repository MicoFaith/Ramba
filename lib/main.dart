import 'package:material_ui/material_ui.dart';

import 'data/video_library.dart';
import 'navigation/ramba_route.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'services/session_store.dart';
import 'state/cart.dart';
import 'state/favorites.dart';
import 'state/notifications.dart';
import 'state/recent.dart';
import 'state/session.dart';
import 'theme/ramba_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await VideoLibrary.load();
  // The real accounts service and secure login storage. Tests use the demo ones.
  sessionStore = SecureSessionStore();
  authService = HttpAuthService();
  runApp(const RambaApp());
}

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

class RambaApp extends StatefulWidget {
  const RambaApp({super.key});

  @override
  State<RambaApp> createState() => _RambaAppState();
}

class _RambaAppState extends State<RambaApp> {
  @override
  void initState() {
    super.initState();
    sessionExpired.addListener(_backToLogin);
  }

  @override
  void dispose() {
    sessionExpired.removeListener(_backToLogin);
    super.dispose();
  }

  /// The server no longer accepts this login (for example it expired).
  void _backToLogin() {
    favorites.clear();
    cart.clear();
    recentlyViewed.clear();
    notifications.reset();
    sessionStore.clear();
    _navigatorKey.currentState?.pushAndRemoveUntil(
      rambaRoute<void>(const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ramba',
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildRambaTheme(),
      home: const SplashScreen(),
    );
  }
}
