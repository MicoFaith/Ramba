import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Scrollable, SizedBox, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, TextField;

import 'package:ramba/data/products.dart';
import 'package:ramba/main.dart';
import 'package:ramba/screens/cart_screen.dart';
import 'package:ramba/screens/checkout_screen.dart';
import 'package:ramba/screens/home_screen.dart';
import 'package:ramba/screens/home_shell.dart';
import 'package:ramba/screens/login_screen.dart';
import 'package:ramba/screens/notifications_screen.dart';
import 'package:ramba/screens/order_detail_screen.dart';
import 'package:ramba/screens/order_success_screen.dart';
import 'package:ramba/screens/orders_screen.dart';
import 'package:ramba/screens/payment_screen.dart';
import 'package:ramba/screens/product_detail_screen.dart';
import 'package:ramba/screens/profile_screen.dart';
import 'package:ramba/screens/search_results_screen.dart';
import 'package:ramba/services/order_service.dart';
import 'package:ramba/state/app_nav.dart';
import 'package:ramba/state/cart.dart';
import 'package:ramba/state/favorites.dart';
import 'package:ramba/state/notifications.dart';
import 'package:ramba/state/session.dart';
import 'package:ramba/widgets/home_widgets.dart';
import 'package:ramba/widgets/product_widgets.dart';
import 'package:ramba/widgets/ramba_button.dart';

class CreatedOrder {
  CreatedOrder(this.method, this.phone);

  final String method;
  final String phone;
}

/// A stand-in for the backend so the tests need no server.
class FakeOrderService implements OrderService {
  final List<CreatedOrder> created = [];
  final List<OrderResult> history = [];
  OrderState nextState = OrderState.pendingPayment;
  String? failReason;
  OrderException? createError;
  OrderException? listError;

  @override
  Future<OrderResult> createOrder({
    required List<OrderItem> items,
    required String name,
    required String phone,
    required String address,
    required String method,
  }) async {
    if (createError != null) throw createError!;
    created.add(CreatedOrder(method, phone));
    final lines = [
      for (final item in items)
        () {
          final product = catalog.firstWhere((p) => p.id == item.productId);
          return OrderLineInfo(
            productId: product.id,
            name: product.name,
            quantity: item.quantity,
            unitPriceFrw: product.priceFrw,
          );
        }(),
    ];
    final result = OrderResult(
      id: 'RMB-12345',
      state: method == 'cash' ? OrderState.confirmed : OrderState.pendingPayment,
      totalFrw: cart.subtotal,
      itemCount: cart.itemCount,
      testMode: true,
      createdAt: DateTime(2026, 11, 27, 10, 15),
      lines: lines,
      method: method,
      address: address,
      customerName: name,
      phone: phone,
    );
    history.insert(0, result);
    return result;
  }

  @override
  Future<OrderResult> fetchOrder(String id) async {
    return OrderResult(
      id: id,
      state: nextState,
      totalFrw: cart.subtotal,
      itemCount: cart.itemCount,
      testMode: true,
      reason: failReason,
    );
  }

  @override
  Future<List<OrderResult>> listOrders() async {
    if (listError != null) throw listError!;
    return List.of(history);
  }
}
late FakeOrderService fakeOrders;

/// Logs in with the demo account and lands on the home screen. Animations
/// are switched off (as the "reduce motion" setting does) so the moving
/// background never keeps the test waiting.
Future<void> openHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  fakeOrders = FakeOrderService();
  orderService = fakeOrders;
  session.signOut();
  favorites.clear();
  cart.clear();
  notifications.reset();

  await tester.pumpWidget(const RambaApp());
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextField).at(0), 'faith@gmail.com');
  await tester.enterText(find.byType(TextField).at(1), 'secret12');
  await tester.pump();
  await tester.tap(find.text('Continue'));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextField).at(0), '123456');
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
}

/// Taps a bottom navigation tab by its name.
Future<void> openTab(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(
      of: find.byType(RambaBottomNav),
      matching: find.text(name),
    ),
  );
  await tester.pumpAndSettle();
}

/// Taps the round back button at the top of a page.
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
  await tester.pumpAndSettle();
}

/// Adds the first product with a "+" button on screen to the cart.
Future<Product> addFirstProduct(WidgetTester tester) async {
  final button = find.byType(AddToCartButton).first;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  final product = tester.widget<AddToCartButton>(button).product;
  await tester.tap(button);
  await tester.pumpAndSettle();
  return product;
}

void main() {
  setUpAll(() async {
    final bytes = File('assets/fonts/Inter.ttf').readAsBytesSync();
    final loader = FontLoader('Inter')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  });

  testWidgets('logging in opens the home screen', (tester) async {
    await openHome(tester);

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Search furniture'), findsOneWidget);
    expect(find.text('New this week'), findsOneWidget);
    final nav = find.byType(RambaBottomNav);
    for (final tab in ['Home', 'Categories', 'Favorites', 'Cart']) {
      expect(
        find.descendant(of: nav, matching: find.text(tab)),
        findsOneWidget,
      );
    }
    // The old Profile tab is gone: Profile is the avatar in the header.
    expect(
      find.descendant(of: nav, matching: find.text('Profile')),
      findsNothing,
    );
    await closeApp(tester);
  });

  testWidgets('the home page scrolls down through categories', (tester) async {
    await openHome(tester);

    expect(find.text('Top rated'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Explore all furniture'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Explore all furniture'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('the header has a bell on the left and a profile on the right',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    final bell = tester.getCenter(find.bySemanticsLabel('Notifications, 3 unread'));
    final search = tester.getCenter(find.bySemanticsLabel('Search for furniture'));
    final profile = tester.getCenter(find.bySemanticsLabel('Your profile'));
    expect(bell.dx, lessThan(search.dx));
    expect(search.dx, lessThan(profile.dx));
    expect((bell.dy - profile.dy).abs(), lessThan(4));
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('the bell shows the messages and clears the unread count',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    tester.semantics.tap(find.semantics.byLabel('Notifications, 3 unread'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('Welcome to Ramba'), findsOneWidget);

    await goBack(tester);
    await tester.pumpAndSettle();
    expect(notifications.unreadCount, 0);
    expect(find.bySemanticsLabel('Notifications'), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('the avatar opens the profile and logging out works',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    tester.semantics.tap(find.semantics.byLabel('Your profile'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    await tester.tap(find.text('Log out').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out').last);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
    expect(cart.isEmpty, isTrue);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('a category chip filters the products', (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    tester.semantics.tap(find.semantics.byLabel('Bedroom category'));
    await tester.pumpAndSettle();
    expect(find.text('Huye Bed Frame'), findsOneWidget);
    expect(find.text('Lamu Armchair'), findsNothing);
    expect(find.text('New this week'), findsNothing);

    tester.semantics.tap(find.semantics.byLabel('All category'));
    await tester.pumpAndSettle();
    expect(find.text('New this week'), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('tapping a card opens the product page', (tester) async {
    await openHome(tester);

    final card = find.byType(ProductCard).first;
    final product = tester.widget<ProductCard>(card).product;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.text(product.name), findsWidgets);
    expect(find.text('Add to cart'), findsOneWidget);
    expect(find.text('Buy now'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the heart saves a product and Favorites shows it',
      (tester) async {
    await openHome(tester);

    final heart = find.byType(FavoriteButton).first;
    await tester.ensureVisible(heart);
    await tester.pumpAndSettle();
    final product = tester.widget<FavoriteButton>(heart).product;
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(favorites.contains(product.id), isTrue);

    await openTab(tester, 'Favorites');
    expect(find.text('No favorites yet'), findsNothing);
    expect(find.text(product.name), findsWidgets);

    // Tapping again removes it, and the empty state returns.
    await tester.tap(find.byType(FavoriteButton).last);
    await tester.pumpAndSettle();
    expect(favorites.contains(product.id), isFalse);
    expect(find.text('No favorites yet'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the heart works with a screen reader too', (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    final heart = find.byType(FavoriteButton).first;
    final product = tester.widget<FavoriteButton>(heart).product;
    await tester.ensureVisible(heart);
    await tester.pumpAndSettle();
    tester.semantics.tap(
      find.semantics.byLabel('Save ${product.name} to favorites').first,
    );
    await tester.pumpAndSettle();
    expect(favorites.contains(product.id), isTrue);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('the + button adds to the cart and the Cart tab shows a count',
      (tester) async {
    await openHome(tester);

    final product = await addFirstProduct(tester);
    expect(cart.quantityOf(product.id), 1);
    expect(find.text('${product.name} added to cart'), findsOneWidget);

    await openTab(tester, 'Cart');
    expect(find.byType(CartScreen), findsOneWidget);
    expect(find.text('Cart (1)'), findsOneWidget);
    expect(find.text('Checkout'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the cart changes quantity and removes with undo',
      (tester) async {
    await openHome(tester);

    final product = await addFirstProduct(tester);
    await openTab(tester, 'Cart');

    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Cart (2)'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    expect(cart.isEmpty, isTrue);
    expect(find.text('Your cart is empty'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(cart.quantityOf(product.id), 2);
    await closeApp(tester);
  });

  testWidgets('an empty cart sends you back to shop', (tester) async {
    await openHome(tester);

    await openTab(tester, 'Cart');
    expect(find.text('Your cart is empty'), findsOneWidget);
    await tester.tap(find.text('Start shopping'));
    await tester.pumpAndSettle();
    expect(find.text('New this week'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('Buy now goes straight to checkout', (tester) async {
    await openHome(tester);

    final card = find.byType(ProductCard).first;
    final product = tester.widget<ProductCard>(card).product;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card, warnIfMissed: false);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buy now'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(cart.quantityOf(product.id), 1);
    await closeApp(tester);
  });

  Future<void> fillDelivery(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(0), 'Faith Mico');
    await tester.enterText(find.byType(TextField).at(1), '788123456');
    await tester.enterText(find.byType(TextField).at(2), 'Kimironko, KG 11 Ave');
    await tester.pump();
  }

  Future<void> openCheckout(WidgetTester tester) async {
    await addFirstProduct(tester);
    await openTab(tester, 'Cart');
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
  }

  testWidgets('checkout asks for missing details in words', (tester) async {
    await openHome(tester);
    await openCheckout(tester);

    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(OrderSuccessScreen), findsNothing);
    expect(find.text('Enter where to deliver'), findsOneWidget);
    expect(fakeOrders.created, isEmpty);
    await closeApp(tester);
  });

  testWidgets('pay on handover places the order straight away',
      (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await fillDelivery(tester);

    await tester.scrollUntilVisible(find.text('Pay on handover'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Pay on handover'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();

    expect(fakeOrders.created.single.method, 'cash');
    expect(find.byType(OrderSuccessScreen), findsOneWidget);
    expect(find.text('Order placed'), findsOneWidget);
    expect(find.text('Pay on handover'), findsOneWidget);
    expect(cart.isEmpty, isTrue);
    expect(notifications.items.first.title, startsWith('Order RMB-'));

    await tester.tap(find.text('Continue shopping'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);
    expect(AppTabs.current.value, AppTabs.home);
    await closeApp(tester);
  });

  testWidgets('the profile shows the logged-in account, not a made-up one',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);
    expect(session.user!.name, 'Faith Mico');
    expect(session.user!.initial, 'F');

    tester.semantics.tap(find.semantics.byLabel('Your profile'));
    await tester.pumpAndSettle();
    expect(find.text('Faith Mico'), findsOneWidget);
    expect(find.text('faith@gmail.com'), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('checkout starts from the account name', (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    final name = tester.widget<TextField>(find.byType(TextField).at(0));
    expect(name.controller!.text, 'Faith Mico');
    await closeApp(tester);
  });

  Future<void> openMyOrders(WidgetTester tester) async {
    tester.semantics.tap(find.semantics.byLabel('Your profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My orders'));
    await tester.pumpAndSettle();
    expect(find.byType(OrdersScreen), findsOneWidget);
  }

  testWidgets('My orders is empty before the first purchase', (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);
    await openMyOrders(tester);

    expect(find.text('No orders yet'), findsOneWidget);
    await tester.tap(find.text('Start shopping'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(OrdersScreen), findsNothing);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('My orders explains a connection problem and can retry',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);
    fakeOrders.listError = const OrderException('We could not reach the server.');
    await openMyOrders(tester);
    expect(find.text('Could not load your orders'), findsOneWidget);
    expect(find.text('We could not reach the server.'), findsOneWidget);

    fakeOrders.listError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No orders yet'), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('a placed order shows in My orders, with details and Order again',
      (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await fillDelivery(tester);
    await tester.scrollUntilVisible(find.text('Pay on handover'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Pay on handover'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(OrderSuccessScreen), findsOneWidget);

    final placed = fakeOrders.history.single;
    await tester.tap(find.text('View my orders'));
    await tester.pumpAndSettle();
    expect(find.byType(OrdersScreen), findsOneWidget);
    expect(find.text('RMB-12345'), findsOneWidget);
    expect(find.text('Pay on handover'), findsOneWidget);
    expect(find.textContaining('27 Nov 2026'), findsOneWidget);

    await tester.tap(find.text('RMB-12345'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text(placed.lines.first.name), findsOneWidget);
    expect(find.text('Kimironko, KG 11 Ave'), findsOneWidget);
    expect(find.text('Pay on handover'), findsWidgets);
    expect(cart.isEmpty, isTrue);

    await tester.tap(find.text('Order again'));
    await tester.pumpAndSettle();
    expect(cart.quantityOf(placed.lines.first.productId), placed.lines.first.quantity);
    expect(find.byType(OrderDetailScreen), findsNothing);
    expect(AppTabs.current.value, AppTabs.cart);
    await closeApp(tester);
  });

  testWidgets('logging out ends the session', (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);
    expect(session.signedIn, isTrue);

    tester.semantics.tap(find.semantics.byLabel('Your profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out').last);
    await tester.pumpAndSettle();
    expect(session.signedIn, isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('MoMo: asks the phone, then confirms once MTN says paid',
      (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await fillDelivery(tester);

    await tester.tap(find.byType(RambaButton).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Waiting for the customer to approve on their phone.
    expect(find.byType(PaymentScreen), findsOneWidget);
    expect(find.text('Check your phone'), findsOneWidget);
    expect(fakeOrders.created.single.method, 'momo');
    expect(fakeOrders.created.single.phone, '788123456');
    expect(cart.isEmpty, isFalse, reason: 'cart stays until the money is confirmed');

    // The customer approves; the next check finds the order paid.
    fakeOrders.nextState = OrderState.paid;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.byType(OrderSuccessScreen), findsOneWidget);
    expect(cart.isEmpty, isTrue);
    expect(notifications.items.first.body, contains('MTN Mobile Money'));
    await closeApp(tester);
  });

  testWidgets('MoMo: a declined payment keeps the cart and lets you retry',
      (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await fillDelivery(tester);

    await tester.tap(find.byType(RambaButton).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PaymentScreen), findsOneWidget);

    fakeOrders.nextState = OrderState.paymentFailed;
    fakeOrders.failReason = 'The payment was declined.';
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Payment not completed'), findsOneWidget);
    expect(find.text('The payment was declined.'), findsOneWidget);

    await tester.tap(find.text('Back to checkout'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(cart.isEmpty, isFalse);
    await closeApp(tester);
  });

  testWidgets('a server problem is explained and nothing is charged',
      (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await fillDelivery(tester);

    fakeOrders.createError = const OrderException(
      'MTN MoMo needs an MTN number starting 078 or 079.',
    );
    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();

    expect(find.byType(PaymentScreen), findsNothing);
    expect(
      find.text('MTN MoMo needs an MTN number starting 078 or 079.'),
      findsOneWidget,
    );
    expect(cart.isEmpty, isFalse);
    await closeApp(tester);
  });
  testWidgets('search finds matching furniture', (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    tester.semantics.tap(find.semantics.byLabel('Search for furniture'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultsScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'chair');
    await tester.pumpAndSettle();
    expect(find.text('2 results'), findsOneWidget);
    expect(find.text('Lamu Armchair'), findsOneWidget);
    expect(find.text('Rubavu Chair'), findsOneWidget);
    expect(find.text('Gisenyi Sofa'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No furniture found'), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('results can be sorted by price', (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    tester.semantics.tap(find.semantics.byLabel('Search for furniture'));
    await tester.pumpAndSettle();
    expect(find.text('Sort by: Relevance'), findsOneWidget);

    await tester.tap(find.text('Sort by: Relevance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price: low to high'));
    await tester.pumpAndSettle();

    expect(find.text('Sort by: Price: low to high'), findsOneWidget);
    // The cheapest piece comes first, before the second cheapest.
    final cheapest = tester.getTopLeft(find.text('Rubavu Chair'));
    final next = tester.getTopLeft(find.text('Nyabarongo Bedside Table'));
    expect(cheapest.dy, lessThan(next.dy + 1));
    expect(cheapest.dx, lessThan(next.dx));
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('a category tile opens results for that category',
      (tester) async {
    await openHome(tester);

    await openTab(tester, 'Categories');
    await tester.tap(find.text('Dining'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchResultsScreen), findsOneWidget);
    expect(find.text('Akagera Table'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the app stays tidy with very large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openHome(tester);

    expect(find.text('New this week'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await addFirstProduct(tester);
    await openTab(tester, 'Cart');
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await goBack(tester);
    await tester.pumpAndSettle();
    await openTab(tester, 'Home');
    final card = find.byType(ProductCard).first;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });
}
