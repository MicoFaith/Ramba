import 'package:material_ui/material_ui.dart';

import '../state/app_nav.dart';
import '../state/cart.dart';
import '../state/favorites.dart';
import '../state/listings.dart';
import '../state/notifications.dart';
import '../utils/layout.dart';
import '../widgets/auth_widgets.dart' show AuthMetrics;
import '../widgets/home_widgets.dart';
import '../widgets/liquid_background.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'favorites_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// The signed-in app: five tabs (Home, Categories, Favorites, Cart, Account) over a
/// soft moving background, with the bottom navigation bar.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  @override
  void initState() {
    super.initState();
    AppTabs.current.value = AppTabs.home;
    AppTabs.current.addListener(_hideMessage);
    // Pull in what other people are selling, renting and giving away.
    listings.refresh();
    notifications.load();
  }

  @override
  void dispose() {
    AppTabs.current.removeListener(_hideMessage);
    super.dispose();
  }

  // A message from one tab (like "added to cart") would otherwise sit on top
  // of the next tab's buttons, for example Checkout.
  void _hideMessage() => ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();

  void _select(int index) => AppTabs.current.value = index;

  @override
  Widget build(BuildContext context) {
    final scale = shopScale(MediaQuery.sizeOf(context).width);

    return ValueListenableBuilder<int>(
      valueListenable: AppTabs.current,
      builder: (context, index, _) {
        // Back on another tab returns to Home first, as people expect.
        return PopScope(
          canPop: index == AppTabs.home,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _select(AppTabs.home);
          },
          child: LiquidBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AuthMetrics.maxWidth),
                  child: IndexedStack(
                    index: index,
                    children: [
                      const HomeScreen(),
                      const CategoriesScreen(),
                      FavoritesScreen(
                        onBrowse: () => _select(AppTabs.home),
                      ),
                      const CartScreen(),
                      const AccountTab(),
                    ],
                  ),
                ),
              ),
              bottomNavigationBar: Align(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AuthMetrics.maxWidth),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([favorites, cart]),
                    builder: (context, _) => RambaBottomNav(
                      scale: scale,
                      currentIndex: index,
                      onTap: _select,
                      badges: [
                        0,
                        0,
                        favorites.products.length,
                        cart.itemCount,
                        0,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
