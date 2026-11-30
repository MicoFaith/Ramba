import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../screens/product_detail_screen.dart';

/// Which bottom tab is showing. Shared so any screen can switch tabs.
class AppTabs {
  static const int home = 0;
  static const int categories = 1;
  static const int favorites = 2;
  static const int cart = 3;
  static const int account = 4;

  static final ValueNotifier<int> current = ValueNotifier<int>(home);
}

/// Goes back to the main tabs and shows the cart.
void openCart(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
  AppTabs.current.value = AppTabs.cart;
}

/// Goes back to the main tabs and shows the home screen.
void openHomeTab(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
  AppTabs.current.value = AppTabs.home;
}

/// Goes back to the main tabs and shows the account tab.
void openAccountTab(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
  AppTabs.current.value = AppTabs.account;
}

/// Opens the full page for a product.
void openProduct(BuildContext context, Product product) {
  Navigator.of(context).push(
    rambaRoute<void>(ProductDetailScreen(product: product)),
  );
}
