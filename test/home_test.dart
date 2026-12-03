import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Scrollable, SizedBox, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AlertDialog, Icons, Navigator, TextField;
import 'package:ramba/navigation/ramba_route.dart';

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
import 'package:ramba/screens/claim_screen.dart';
import 'package:ramba/screens/post_item_screen.dart';
import 'package:ramba/screens/sell_screen.dart';
import 'package:ramba/services/api_client.dart';
import 'package:ramba/services/market_service.dart';
import 'package:ramba/services/order_service.dart';
import 'package:ramba/state/app_nav.dart';
import 'package:ramba/utils/format.dart';
import 'package:ramba/state/listings.dart';
import 'package:ramba/state/cart.dart';
import 'package:ramba/state/favorites.dart';
import 'package:ramba/state/notifications.dart';
import 'package:ramba/state/recent.dart';
import 'package:ramba/state/session.dart';
import 'package:ramba/widgets/home_widgets.dart';
import 'package:ramba/widgets/product_widgets.dart';
import 'package:ramba/widgets/ramba_button.dart';

class CreatedOrder {
  CreatedOrder(this.items, this.phone);

  final List<OrderItem> items;
  final String phone;

  int? get rentDays => items.first.rentDays;
}

/// A stand-in for the backend so the tests need no server.
class FakeOrderService implements OrderService {
  final List<CreatedOrder> created = [];
  final List<OrderResult> history = [];
  OrderState nextState = OrderState.pendingPayment;

  /// What a new order starts as. Paid skips the "check your phone" step.
  OrderState createState = OrderState.pendingPayment;
  String? failReason;
  OrderException? createError;
  OrderException? listError;
  OrderException? claimError;
  final List<String> claimed = [];
  final List<String> actions = [];

  @override
  Future<OrderResult> createOrder({
    required List<OrderItem> items,
    required String name,
    required String phone,
    required String address,
  }) async {
    if (createError != null) throw createError!;
    created.add(CreatedOrder(items, phone));
    final lines = [
      for (final item in items)
        () {
          final product = productById(item.productId)!;
          final days = item.rentDays;
          return OrderLineInfo(
            productId: product.id,
            name: product.name,
            quantity: item.quantity,
            unitPriceFrw:
                days == null ? product.priceFrw : product.rentPerDayFrw * days,
            mode: days == null ? 'buy' : 'rent',
            rentDays: days,
            depositFrw: days == null ? 0 : product.depositFrw,
          );
        }(),
    ];
    final total = lines.fold<int>(
      0,
      (sum, l) => sum + l.totalFrw + l.depositTotalFrw,
    );
    final result = OrderResult(
      id: 'RMB-12345',
      state: createState,
      totalFrw: total,
      itemCount: lines.fold(0, (sum, l) => sum + l.quantity),
      testMode: true,
      createdAt: DateTime(2026, 11, 27, 10, 15),
      lines: lines,
      shipments: [
        ShipmentInfo(
          id: 'RMB-12345-1',
          sellerName: 'Ramba',
          deliveryByRamba: true,
          state: createState == OrderState.pendingPayment
              ? ShipmentState.awaitingPayment
              : ShipmentState.rambaArranging,
          lineIndexes: [for (var i = 0; i < lines.length; i++) i],
          actions: createState == OrderState.pendingPayment
              ? const []
              : const ['cancel'],
        ),
      ],
      address: address,
      customerName: name,
      phone: phone,
    );
    history.insert(0, result);
    return result;
  }

  @override
  Future<OrderResult> claimDonation({
    required String listingId,
    required String phone,
    required String address,
  }) async {
    if (claimError != null) throw claimError!;
    claimed.add(listingId);
    final result = OrderResult(
      id: 'RMB-77777',
      state: OrderState.confirmed,
      totalFrw: 0,
      itemCount: 1,
      testMode: true,
      method: 'donation',
      lines: [
        OrderLineInfo(
          productId: listingId,
          name: 'Donated desks',
          quantity: 1,
          unitPriceFrw: 0,
          mode: 'donate',
        ),
      ],
      address: address,
      phone: phone,
    );
    history.insert(0, result);
    return result;
  }

  @override
  Future<OrderResult> shipmentAction(
    String orderId,
    String shipmentId,
    String action,
  ) async {
    actions.add(action);
    final base = history.first;
    final done = action == 'received';
    final updated = OrderResult(
      id: base.id,
      state: done ? OrderState.paid : OrderState.cancelled,
      totalFrw: base.totalFrw,
      itemCount: base.itemCount,
      testMode: true,
      lines: base.lines,
      shipments: [
        ShipmentInfo(
          id: shipmentId,
          sellerName: 'Ramba',
          deliveryByRamba: true,
          state: done ? ShipmentState.completed : ShipmentState.cancelled,
          lineIndexes: base.shipments.first.lineIndexes,
        ),
      ],
    );
    history[0] = updated;
    return updated;
  }

  @override
  Future<OrderResult> fetchOrder(String id) async {
    final known = history.where((o) => o.id == id).firstOrNull;
    // An order that is not paid yet moves on to whatever the test chose.
    if (known != null && known.state != OrderState.pendingPayment) return known;
    return OrderResult(
      id: id,
      state: nextState,
      totalFrw: known?.totalFrw ?? cart.subtotal,
      itemCount: known?.itemCount ?? cart.itemCount,
      testMode: true,
      reason: failReason,
      createdAt: known?.createdAt,
      lines: known?.lines ?? const [],
      shipments: known?.shipments ?? const [],
      address: known?.address ?? '',
      customerName: known?.customerName ?? '',
      phone: known?.phone ?? '',
    );
  }

  @override
  Future<List<OrderResult>> listOrders() async {
    if (listError != null) throw listError!;
    return List.of(history);
  }
}
late FakeOrderService fakeOrders;

/// A stand-in for the listings and selling part of the backend.
class FakeMarketService implements MarketService {
  List<Product> listed = [];
  final List<NewListing> created = [];
  final List<String> removed = [];
  final List<String> saleActions = [];
  List<SaleInfo> sales = [];
  Earnings earningsNow = const Earnings(
    feePercent: 5,
    onHoldFrw: 95000,
    pendingFrw: 0,
    paidFrw: 0,
    payoutPhone: '+250788111222',
  );
  OrgResult orgResult =
      const OrgResult(name: 'GS Kicukiro', kind: 'school', verified: true);
  ApiException? createError;
  ReviewList reviewList = const ReviewList();
  List<OrderNotice> notices = [];
  final List<(String, int, String)> reviewsSent = [];

  @override
  Future<ReviewList> fetchReviews(String listingId) async => reviewList;

  @override
  Future<void> submitReview(String listingId, int rating, String comment) async =>
      reviewsSent.add((listingId, rating, comment));

  @override
  Future<List<OrderNotice>> fetchNotifications() async => notices;

  @override
  Future<PriceGuide?> priceGuide({
    required ListingKind kind,
    required ProductCategory category,
    required String condition,
  }) async =>
      kind == ListingKind.rent
          ? const PriceGuide(
              minFrw: 500,
              maxFrw: 9600,
              suggestedMinFrw: 500,
              suggestedMaxFrw: 6500,
            )
          : const PriceGuide(
              minFrw: 2000,
              maxFrw: 270000,
              suggestedMinFrw: 18000,
              suggestedMaxFrw: 180000,
            );

  @override
  Future<List<Product>> fetchListings() async =>
      listed.isEmpty ? seedCatalog : listed;

  @override
  Future<List<Product>> myListings() async =>
      [for (final p in listed) if (p.isMine) p];

  @override
  Future<String> uploadPhoto(Uint8List bytes) async => '/uploads/x.png';

  @override
  Future<Product> createListing(NewListing listing) async {
    if (createError != null) throw createError!;
    created.add(listing);
    return seedCatalog.first;
  }

  @override
  Future<void> removeListing(String id) async => removed.add(id);

  @override
  Future<List<SaleInfo>> listSales() async => sales;

  @override
  Future<SaleInfo> saleAction(
    String orderId,
    String shipmentId,
    String action, {
    String? reason,
  }) async {
    saleActions.add(action);
    sales = [];
    return SaleInfo(
      orderId: orderId,
      shipmentId: shipmentId,
      state: ShipmentState.preparing,
      deliveryByRamba: false,
      lines: const [],
      grossFrw: 0,
      feeFrw: 0,
      netFrw: 0,
      feePercent: 5,
    );
  }

  @override
  Future<Earnings> earnings() async => earningsNow;

  @override
  Future<OrgResult> registerOrganisation({
    required String name,
    required String kind,
    String? registrationNumber,
  }) async =>
      OrgResult(name: name, kind: kind, verified: orgResult.verified);
}

late FakeMarketService fakeMarket;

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
  fakeMarket = FakeMarketService();
  marketService = fakeMarket;
  listings.reset();
  session.signOut();
  favorites.clear();
  cart.clear();
  notifications.reset();
  recentlyViewed.clear();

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

Future<void> showFeatured(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Featured this week'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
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

/// Scrolls the home page until product cards are on screen.
Future<void> showCards(WidgetTester tester) async {
  for (var i = 0; i < 12 && find.byType(ProductCard).evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
}
/// Adds the first product with a "+" button on screen to the cart.
Future<Product> addFirstProduct(WidgetTester tester) async {
  // Cards further down the page are only built once they scroll near.
  for (var i = 0; i < 12 && find.byType(AddToCartButton).evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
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
    await showFeatured(tester);
    expect(find.text('Featured this week'), findsOneWidget);
    final nav = find.byType(RambaBottomNav);
    for (final tab in ['Home', 'Categories', 'Favorites', 'Cart', 'Account']) {
      expect(
        find.descendant(of: nav, matching: find.text(tab)),
        findsOneWidget,
      );
    }
    // Account is the last tab; the avatar in the header opens it too.
    expect(
      find.descendant(of: nav, matching: find.text('Profile')),
      findsNothing,
    );
    await closeApp(tester);
  });

  testWidgets('the home page scrolls down through categories', (tester) async {
    await openHome(tester);

    await tester.scrollUntilVisible(
      find.text('Got something to pass on?'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Got something to pass on?'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Explore everything'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Explore everything'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('the header has a bell on the left and a profile on the right',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);

    final bell = tester.getCenter(find.bySemanticsLabel('Notifications'));
    final search = tester.getCenter(find.bySemanticsLabel('Search for furniture'));
    final profile = tester.getCenter(find.bySemanticsLabel('Your profile'));
    expect(bell.dx, lessThan(search.dx));
    expect(search.dx, lessThan(profile.dx));
    expect((bell.dy - profile.dy).abs(), lessThan(4));
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('the bell shows real order updates and clears the unread count',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openHome(tester);
    expect(find.bySemanticsLabel('Notifications'), findsOneWidget);
    expect(notifications.items, isEmpty);

    fakeMarket.notices = [
      OrderNotice(
        id: 'n1',
        title: 'Your order is on the way',
        body: 'Kivu Sideboard left the seller.',
        at: DateTime.now(),
        orderId: 'RMB-1',
        seller: false,
      ),
    ];
    await notifications.load();
    await tester.pumpAndSettle();

    tester.semantics.tap(find.semantics.byLabel('Notifications, 1 unread'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('Your order is on the way'), findsOneWidget);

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
    expect(AppTabs.current.value, AppTabs.account);
    expect(find.byType(AccountTab), findsOneWidget);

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
    expect(find.text('Featured this week'), findsNothing);

    tester.semantics.tap(find.semantics.byLabel('All category'));
    await tester.pumpAndSettle();
    await showFeatured(tester);
    expect(find.text('Featured this week'), findsOneWidget);
    await closeApp(tester);
    handle.dispose();
  });

  testWidgets('tapping a card opens the product page', (tester) async {
    await openHome(tester);
    await showCards(tester);

    final card = find.byType(ProductCard).first;
    final shown = tester.widget<ProductCard>(card).product;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.text(shown.name), findsWidgets);

    // A buyable item has the buy buttons.
    await goBack(tester);
    final product = seedCatalog.firstWhere((p) => p.canBuy);
    openProduct(tester.element(find.byType(HomeScreen)), product);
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
    await showCards(tester);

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
    await showCards(tester);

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
    await showFeatured(tester);
    expect(find.text('Featured this week'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('Buy now goes straight to checkout', (tester) async {
    await openHome(tester);

    final product = seedCatalog.firstWhere((p) => p.canBuy);
    openProduct(tester.element(find.byType(HomeScreen)), product);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buy now'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(cart.quantityOf(product.id), 1);
    await closeApp(tester);
  });

  Future<void> fillDelivery(WidgetTester tester) async {
    // Address can sit below the fold on tall rent checkouts.
    await tester.scrollUntilVisible(
      find.text('Delivery address'),
      200,
      scrollable: find.descendant(
        of: find.byType(CheckoutScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    final fields = find.descendant(
      of: find.byType(CheckoutScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'Faith Mico');
    await tester.enterText(fields.at(1), '788123456');
    await tester.enterText(fields.at(2), 'Kimironko, KG 11 Ave');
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

  testWidgets('checkout only offers MTN MoMo, with money held by Ramba',
      (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await tester.scrollUntilVisible(
      find.textContaining('Ramba holds your money'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('MTN Mobile Money'), findsOneWidget);
    expect(find.text('Pay on handover'), findsNothing);
    expect(find.textContaining('Ramba holds your money'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a paid order is placed and shown as such', (tester) async {
    await openHome(tester);
    await openCheckout(tester);
    await fillDelivery(tester);
    fakeOrders.createState = OrderState.paid;

    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();

    expect(fakeOrders.created.single.rentDays, isNull);
    expect(find.byType(OrderSuccessScreen), findsOneWidget);
    expect(find.text('Order placed'), findsOneWidget);
    expect(find.text('MTN Mobile Money'), findsOneWidget);
    expect(cart.isEmpty, isTrue);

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
    fakeOrders.createState = OrderState.paid;
    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(OrderSuccessScreen), findsOneWidget);

    final placed = fakeOrders.history.single;
    await tester.tap(find.text('View my orders'));
    await tester.pumpAndSettle();
    expect(find.byType(OrdersScreen), findsOneWidget);
    expect(find.text('RMB-12345'), findsOneWidget);
    expect(find.text('Ramba is arranging delivery'), findsOneWidget);
    expect(find.textContaining('27 Nov 2026'), findsOneWidget);

    await tester.tap(find.text('RMB-12345'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text(placed.lines.first.name), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kimironko, KG 11 Ave'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kimironko, KG 11 Ave'), findsOneWidget);
    expect(find.text('Delivered by Ramba'), findsOneWidget);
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
    expect(fakeOrders.created.single.phone, '788123456');
    expect(cart.isEmpty, isFalse, reason: 'cart stays until the money is confirmed');

    // The customer approves; the next check finds the order paid.
    fakeOrders.nextState = OrderState.paid;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.byType(OrderSuccessScreen), findsOneWidget);
    expect(cart.isEmpty, isTrue);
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
    expect(find.text('5 results'), findsOneWidget);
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
    // Prices only go up from the top of the list.
    final shown = tester
        .widgetList<ProductCard>(find.byType(ProductCard))
        .map((c) => c.product.sortPrice)
        .toList();
    expect(shown.length, greaterThan(3));
    expect(shown, orderedEquals([...shown]..sort()));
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

    await tester.scrollUntilVisible(
      find.text('Featured this week'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Featured this week'), findsOneWidget);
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

  // ------------------------------------------------------------ marketplace

  const donation = Product(
    id: 'L-900001',
    name: 'Old school desks',
    type: 'Equipment',
    category: ProductCategory.equipment,
    priceFrw: 0,
    description: 'Twenty wooden desks in good shape.',
    kind: ListingKind.donate,
    deliveryByRamba: false,
    district: 'Gasabo',
    sellerName: 'Sandrine',
    condition: 'good',
  );

  Future<void> showProduct(WidgetTester tester, Product product) async {
    openProduct(tester.element(find.byType(HomeScreen)), product);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    // Prefer the top-most page scroll view (product / order detail), not Home.
    final scrollables = find.byType(Scrollable);
    final scrollable = scrollables.evaluate().length > 1
        ? scrollables.last
        : scrollables.first;
    await tester.scrollUntilVisible(finder, 200, scrollable: scrollable);
  }

  testWidgets('a rental item can only be rented, deposit included',
      (tester) async {
    await openHome(tester);
    final table = seedCatalog.firstWhere((p) => p.id == 'akagera-table');
    expect(table.canRent, isTrue);
    expect(table.canBuy, isFalse);
    await showProduct(tester, table);

    expect(find.text('Buy now'), findsNothing);
    expect(find.text('Add to cart'), findsNothing);
    await scrollTo(tester, find.text('How many days?'));
    expect(find.text('How many days?'), findsOneWidget);
    expect(find.text('Deposit (you get it back)'), findsOneWidget);
    expect(find.text('Rent now \u00B7 FRW 68,000'), findsOneWidget);

    await tester.tap(find.text('Rent now \u00B7 FRW 68,000'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(find.text('Rent for 1 day'), findsOneWidget);
    expect(find.text('Total today'), findsOneWidget);

    await fillDelivery(tester);
    fakeOrders.createState = OrderState.paid;
    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();

    final sent = fakeOrders.created.single;
    expect(sent.rentDays, 1);
    expect(sent.items.single.productId, 'akagera-table');
    expect(find.byType(OrderSuccessScreen), findsOneWidget);
    expect(cart.isEmpty, isTrue);
    await closeApp(tester);
  });

  testWidgets('a rental order shows its deposit as refundable', (tester) async {
    await openHome(tester);
    final table = seedCatalog.firstWhere((p) => p.id == 'akagera-table');
    await showProduct(tester, table);
    await tester.tap(find.textContaining('Rent now'));
    await tester.pumpAndSettle();
    await fillDelivery(tester);
    fakeOrders.createState = OrderState.paid;
    await tester.tap(find.byType(RambaButton).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('View my orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RMB-12345'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.textContaining('Rent for 1 day'), findsOneWidget);
    await scrollTo(tester, find.textContaining('(refundable)'));
    expect(find.textContaining('FRW 60,000 (refundable)'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('only organisations can claim a donation', (tester) async {
    await openHome(tester);
    await showProduct(tester, donation);
    expect(find.text('Buy now'), findsNothing);

    await tester.tap(find.text('Claim this donation'));
    await tester.pumpAndSettle();
    expect(find.byType(ClaimScreen), findsOneWidget);
    expect(find.text('Only organisations can claim donations'), findsOneWidget);
    expect(find.text('Claim for free'), findsNothing);

    await tester.tap(find.text('Register my organisation'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'GS Kicukiro');
    await tester.tap(find.text('Register organisation'));
    await tester.pumpAndSettle();

    expect(session.user!.isVerifiedOrg, isTrue);
    expect(find.text('Claiming for GS Kicukiro'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '788555000');
    await tester.enterText(find.byType(TextField).at(1), 'GS Kicukiro, KK 3 Rd');
    await tester.tap(find.text('Claim for free'));
    await tester.pumpAndSettle();

    expect(fakeOrders.claimed, ['L-900001']);
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text('Free donation'), findsWidgets);
    await closeApp(tester);
  });

  testWidgets('an organisation waiting for approval cannot claim yet',
      (tester) async {
    await openHome(tester);
    session.updateUser(
      session.user!.copyWith(
        org: const OrgInfo(name: 'Hope NGO', kind: 'ngo', verified: false),
      ),
    );
    await showProduct(tester, donation);
    await tester.tap(find.text('Claim this donation'));
    await tester.pumpAndSettle();
    expect(find.text('Hope NGO is waiting for approval'), findsOneWidget);
    expect(find.text('Claim for free'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('the owner sees their own item as theirs, not buyable',
      (tester) async {
    await openHome(tester);
    const mine = Product(
      id: 'L-900002',
      name: 'My oak table',
      type: 'Dining',
      category: ProductCategory.dining,
      priceFrw: 100000,
      description: 'Solid oak table, seats six.',
      sellerName: 'Faith',
      isMine: true,
    );
    await showProduct(tester, mine);
    expect(find.textContaining('This is your item'), findsOneWidget);
    expect(find.text('Buy now'), findsNothing);
    await closeApp(tester);
  });

  Future<void> openSell(WidgetTester tester) async {
    await openTab(tester, 'Account');
    await tester.tap(find.text('Sell, rent or donate'));
    await tester.pumpAndSettle();
    expect(find.byType(SellScreen), findsOneWidget);
  }

  Future<void> addListingPhoto(WidgetTester tester) async {
    // 1×1 PNG so MemoryImage can decode the preview tile.
    const png = <int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00,
      0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
      0x00, 0x00, 0x03, 0x00, 0x01, 0x00, 0x05, 0xFE, 0xD4, 0xEF, 0x00, 0x00,
      0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ];
    PostItemScreen.testPickPhoto = () async => Uint8List.fromList(png);
    addTearDown(() => PostItemScreen.testPickPhoto = null);
    await tester.tap(find.text('Add photo'));
    await tester.pumpAndSettle();
  }

  testWidgets('posting an item checks the form, then sends it', (tester) async {
    await openHome(tester);
    await openSell(tester);
    await tester.tap(find.text('Post an item'));
    await tester.pumpAndSettle();
    expect(find.byType(PostItemScreen), findsOneWidget);

    // Tall enough that every field is on screen.
    tester.view.physicalSize = const Size(390, 2800) * 3;
    await tester.pumpAndSettle();

    await tester.tap(find.text('Post item'));
    await tester.pumpAndSettle();
    expect(find.text('Give it a short name'), findsOneWidget);
    expect(find.text('Enter a price'), findsOneWidget);
    expect(find.text('Add at least one photo so buyers can see the item.'),
        findsWidgets);
    expect(find.textContaining('Usual price: FRW 18,000 to FRW 180,000'),
        findsOneWidget);
    expect(fakeMarket.created, isEmpty);

    await addListingPhoto(tester);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Oak dining table');
    await tester.enterText(fields.at(1), 'Solid oak table, seats six people.');
    await tester.enterText(fields.at(2), '900000');
    await tester.enterText(fields.at(3), 'Gasabo');
    await tester.enterText(fields.at(4), 'KG 9 Ave 12, Kimironko');
    await tester.enterText(fields.at(5), '788111222');
    await tester.pump();
    await tester.tap(find.text('Post item'));
    await tester.pumpAndSettle();
    // A price far above the usual range is refused before anything is sent.
    expect(find.text('Too high. The most allowed is FRW 270,000'),
        findsOneWidget);
    expect(fakeMarket.created, isEmpty);

    await tester.enterText(fields.at(2), '100000');
    await tester.pump();
    expect(find.textContaining('You receive about FRW 95,000'), findsOneWidget);
    await tester.tap(find.text('Post item'));
    await tester.pumpAndSettle();

    final listing = fakeMarket.created.single;
    expect(listing.title, 'Oak dining table');
    expect(listing.kind, ListingKind.sale);
    expect(listing.priceFrw, 100000);
    expect(listing.rentPerDayFrw, 0);
    expect(listing.depositFrw, 0);
    expect(listing.donate, isFalse);
    expect(listing.deliveryByRamba, isTrue);
    expect(listing.payoutPhone, '788111222');
    expect(listing.photos, isNotEmpty);
    expect(find.byType(PostItemScreen), findsNothing);
    expect(find.byType(SellScreen), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('renting out asks for a daily price and suggests a deposit',
      (tester) async {
    await openHome(tester);
    await openSell(tester);
    await tester.tap(find.text('Post an item'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 2800) * 3;
    await tester.tap(find.text('Rent it out'));
    await tester.pumpAndSettle();
    // Only the rental prices show: no price to buy.
    expect(find.text('Price (FRW)'), findsNothing);
    expect(find.text('Price to rent, per day (FRW)'), findsOneWidget);
    expect(find.textContaining('Usual price: FRW 500 to FRW 6,500 a day'),
        findsOneWidget);

    await addListingPhoto(tester);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Plastic chairs');
    await tester.enterText(fields.at(1), 'Forty stackable chairs for events.');
    await tester.enterText(fields.at(2), '20000');
    await tester.enterText(fields.at(3), 'Gasabo');
    await tester.enterText(fields.at(4), 'KG 9 Ave 12, Kimironko');
    await tester.enterText(fields.at(5), '788111222');
    await tester.pump();
    await tester.tap(find.text('Post item'));
    await tester.pumpAndSettle();
    expect(find.text('Too high. The most allowed is FRW 9,600 a day'),
        findsOneWidget);
    expect(fakeMarket.created, isEmpty);

    // The seller never types a deposit: Ramba sets it and says so.
    expect(find.text('Refundable deposit (FRW)'), findsNothing);
    await tester.enterText(fields.at(2), '5000');
    await tester.pump();
    expect(find.textContaining('Renters also pay a deposit of FRW 40,000'),
        findsOneWidget);
    await tester.tap(find.text('Post item'));
    await tester.pumpAndSettle();

    final listing = fakeMarket.created.single;
    expect(listing.kind, ListingKind.rent);
    expect(listing.priceFrw, 0);
    expect(listing.rentPerDayFrw, 5000);
    expect(listing.depositFrw, 0); // the server sets it
    expect(listing.photos, isNotEmpty);
    await closeApp(tester);
  });

  testWidgets('a donation needs no price or payout number', (tester) async {
    await openHome(tester);
    await openSell(tester);
    await tester.tap(find.text('Post an item'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 2800) * 3;
    await tester.tap(find.text('Give it away'));
    await tester.pumpAndSettle();
    expect(find.text('Price (FRW)'), findsNothing);
    expect(find.text('Price to rent, per day (FRW)'), findsNothing);
    expect(find.text('MTN number for your money'), findsNothing);

    await addListingPhoto(tester);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Old school desks');
    await tester.enterText(fields.at(1), 'Twenty wooden desks in good shape.');
    await tester.enterText(fields.at(2), 'Gasabo');
    await tester.enterText(fields.at(3), 'GS Remera, KG 5 Ave');
    await tester.pump();
    await tester.tap(find.text('Post item'));
    await tester.pumpAndSettle();

    final listing = fakeMarket.created.single;
    expect(listing.donate, isTrue);
    expect(listing.kind, ListingKind.donate);
    expect(listing.priceFrw, 0);
    expect(listing.payoutPhone, isNull);
    expect(listing.photos, isNotEmpty);
    await closeApp(tester);
  });

  testWidgets('a seller answers an order and sees what they will receive',
      (tester) async {
    await openHome(tester);
    fakeMarket.sales = [
      const SaleInfo(
        orderId: 'RMB-31337',
        shipmentId: 'RMB-31337-1',
        state: ShipmentState.awaitingSeller,
        deliveryByRamba: false,
        lines: [
          SaleLine(
            name: 'Oak dining table',
            quantity: 1,
            unitPriceFrw: 100000,
            mode: 'buy',
          ),
        ],
        grossFrw: 100000,
        feeFrw: 5000,
        netFrw: 95000,
        feePercent: 5,
        actions: ['accept', 'decline'],
      ),
    ];
    await openSell(tester);

    expect(find.text('Your earnings'), findsOneWidget);
    expect(find.text('Needs your answer'), findsOneWidget);
    expect(find.textContaining('You receive FRW 95,000'), findsOneWidget);
    expect(find.textContaining('Ramba keeps FRW 5,000, 5%'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('Accept this order?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Accept'),
      ),
    );
    await tester.pumpAndSettle();
    expect(fakeMarket.saleActions, ['accept']);
    await closeApp(tester);
  });

  testWidgets('a buyer confirms receipt and the order completes',
      (tester) async {
    await openHome(tester);
    final order = OrderResult(
      id: 'RMB-40404',
      state: OrderState.paid,
      totalFrw: 100000,
      itemCount: 1,
      testMode: true,
      createdAt: DateTime(2026, 11, 27, 10, 15),
      lines: const [
        OrderLineInfo(
          productId: 'lamu-armchair',
          name: 'Lamu Armchair',
          quantity: 1,
          unitPriceFrw: 100000,
          sellerName: 'Sandrine',
        ),
      ],
      shipments: const [
        ShipmentInfo(
          id: 'RMB-40404-1',
          sellerName: 'Sandrine',
          deliveryByRamba: false,
          state: ShipmentState.onTheWay,
          lineIndexes: [0],
          actions: ['received'],
        ),
      ],
    );
    fakeOrders.history.add(order);
    Navigator.of(tester.element(find.byType(HomeScreen)))
        .push(rambaRoute<void>(OrderDetailScreen(order: order)));
    await tester.pumpAndSettle();

    expect(find.text('From Sandrine'), findsOneWidget);
    expect(find.text('Delivered by the seller'), findsOneWidget);
    expect(find.text('On the way'), findsWidgets);
    await tester.tap(find.text('I received it'));
    await tester.pumpAndSettle();
    expect(find.text('Did it arrive?'), findsOneWidget);
    await tester.tap(find.text('Yes, I got it'));
    await tester.pumpAndSettle();

    expect(fakeOrders.actions, ['received']);
    expect(find.text('I received it'), findsNothing);
    expect(find.text('Completed'), findsWidgets);
    await closeApp(tester);
  });

  testWidgets('a finished order shows when each step happened and lets the buyer rate',
      (tester) async {
    await openHome(tester);
    final order = OrderResult(
      id: 'RMB-50505',
      state: OrderState.paid,
      totalFrw: 120000,
      itemCount: 1,
      testMode: true,
      createdAt: DateTime(2026, 11, 27, 10, 15),
      lines: const [
        OrderLineInfo(
          productId: 'lamu-armchair',
          name: 'Lamu Armchair',
          quantity: 1,
          unitPriceFrw: 120000,
          sellerName: 'Sandrine',
        ),
      ],
      shipments: [
        ShipmentInfo(
          id: 'RMB-50505-1',
          sellerName: 'Sandrine',
          deliveryByRamba: false,
          state: ShipmentState.completed,
          lineIndexes: const [0],
          history: [
            TrackStep(ShipmentState.awaitingPayment, DateTime(2026, 11, 27, 10, 15)),
            TrackStep(ShipmentState.awaitingSeller, DateTime(2026, 11, 27, 10, 16)),
            TrackStep(ShipmentState.preparing, DateTime(2026, 11, 27, 10, 40)),
            TrackStep(ShipmentState.onTheWay, DateTime(2026, 11, 27, 13, 5)),
            TrackStep(ShipmentState.completed, DateTime(2026, 11, 28, 9, 30)),
          ],
        ),
      ],
    );
    fakeOrders.history.add(order);
    Navigator.of(tester.element(find.byType(HomeScreen)))
        .push(rambaRoute<void>(OrderDetailScreen(order: order)));
    await tester.pumpAndSettle();

    expect(find.text(formatDateTime(DateTime(2026, 11, 27, 13, 5))), findsOneWidget);
    expect(find.text(formatDateTime(DateTime(2026, 11, 28, 9, 30))), findsOneWidget);

    await scrollTo(tester, find.text('Rate Lamu Armchair'));
    await tester.tap(find.text('Rate Lamu Armchair'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // Sending needs at least one star.
    await tester.tap(find.text('Send review'));
    await tester.pumpAndSettle();
    expect(fakeMarket.reviewsSent, isEmpty);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byIcon(Icons.star_outline_rounded),
      ).at(3),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send review'));
    await tester.pumpAndSettle();
    expect(fakeMarket.reviewsSent, [('lamu-armchair', 4, '')]);
    await closeApp(tester);
  });

  testWidgets('a product page shows real reviews, or says there are none',
      (tester) async {
    await openHome(tester);
    final chair = seedCatalog.firstWhere((p) => p.id == 'lamu-armchair');
    await showProduct(tester, chair);
    await scrollTo(tester, find.text('Reviews'));
    expect(find.textContaining('No reviews yet'), findsOneWidget);
    expect(find.text('Verified purchase'), findsNothing);
    Navigator.of(tester.element(find.byType(ProductDetailScreen))).pop();
    await tester.pumpAndSettle();

    fakeMarket.reviewList = ReviewList(
      average: 4.5,
      count: 2,
      reviews: [
        Review(
          name: 'Aline U.',
          rating: 5,
          comment: 'Exactly as described.',
          createdAt: DateTime(2026, 11, 20),
        ),
        Review(name: 'Eric N.', rating: 4, comment: '', createdAt: DateTime(2026, 11, 21)),
      ],
    );
    await showProduct(tester, chair);
    await scrollTo(tester, find.text('Aline U.'));
    expect(find.text('4.5'), findsOneWidget);
    expect(find.textContaining('2 reviews'), findsOneWidget);
    expect(find.text('Exactly as described.'), findsOneWidget);
    expect(find.text('Verified purchase'), findsWidgets);
    await closeApp(tester);
  });

  testWidgets('the quick links open items to buy, rent or get free',
      (tester) async {
    await openHome(tester);
    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Sell'), findsOneWidget);

    await tester.tap(find.text('Rent').first);
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultsScreen), findsOneWidget);
    var shown = tester.widgetList<ProductCard>(find.byType(ProductCard));
    expect(shown, isNotEmpty);
    expect(shown.every((c) => c.product.canRent), isTrue);
    expect(find.text('Lamu Armchair'), findsNothing);

    // The type can be changed on the results page.
    await tester.tap(find.text('Free'));
    await tester.pumpAndSettle();
    shown = tester.widgetList<ProductCard>(find.byType(ProductCard));
    expect(shown, isNotEmpty);
    expect(shown.every((c) => c.product.isDonation), isTrue);
    await closeApp(tester);
  });

  testWidgets('items to buy can be limited by price', (tester) async {
    await openHome(tester);
    await tester.tap(find.text('Buy').first);
    await tester.pumpAndSettle();
    expect(find.text('Under 50,000'), findsOneWidget);

    await tester.tap(find.text('Under 50,000'));
    await tester.pumpAndSettle();
    final shown = tester.widgetList<ProductCard>(find.byType(ProductCard));
    expect(shown, isNotEmpty);
    expect(shown.every((c) => c.product.canBuy && c.product.priceFrw <= 50000), isTrue);
    expect(find.text('Lamu Armchair'), findsNothing);

    // Choosing Rent drops the price limit, which only applies to buying.
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    expect(find.text('Under 50,000'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('checkout fills in the address used last time', (tester) async {
    await openHome(tester);
    final user = session.user!;
    session.updateUser(user.copyWith(address: 'KG 5 Ave 21, Kimironko'));
    final chair = seedCatalog.firstWhere((p) => p.canBuy);
    await showProduct(tester, chair);
    await tester.tap(find.text('Buy now'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(find.text('KG 5 Ave 21, Kimironko'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the Account tab has orders, notifications, selling and log out',
      (tester) async {
    await openHome(tester);
    await openTab(tester, 'Account');
    expect(find.byType(AccountTab), findsOneWidget);
    expect(find.text('Faith Mico'), findsOneWidget);
    expect(find.text('My orders'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Sell, rent or donate'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);

    await tester.tap(find.text('My orders'));
    await tester.pumpAndSettle();
    expect(find.byType(OrdersScreen), findsOneWidget);
    await closeApp(tester);
  });
}