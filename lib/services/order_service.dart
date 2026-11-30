import 'api_client.dart';

/// Where an order's payment stands.
enum OrderState {
  /// Waiting for the customer to approve the MoMo payment on their phone.
  pendingPayment,

  /// MTN confirmed the money. Ramba holds it until the item arrives.
  paid,

  /// Declined, cancelled or timed out. The customer can try again.
  paymentFailed,

  /// A donation that was claimed: nothing to pay.
  confirmed,

  /// Every part of the order was cancelled and refunded.
  cancelled,
}

/// Where one delivery stands. An order has one delivery for each seller.
enum ShipmentState {
  awaitingPayment('awaiting_payment'),
  awaitingSeller('awaiting_seller'),
  preparing('preparing'),
  rambaArranging('ramba_arranging'),
  onTheWay('on_the_way'),
  withRenter('with_renter'),
  completed('completed'),
  cancelled('cancelled');

  const ShipmentState(this.api);

  final String api;

  static ShipmentState fromApi(String? value) => values.firstWhere(
        (s) => s.api == value,
        orElse: () => ShipmentState.awaitingPayment,
      );
}

/// One item and how many, as sent to the server. The server looks up the
/// price itself, so the app never decides what is charged. With [rentDays] the
/// item is rented instead of bought.
class OrderItem {
  const OrderItem(this.productId, this.quantity, {this.rentDays});

  final String productId;
  final int quantity;
  final int? rentDays;
}

/// One line of an order as the server saved it.
class OrderLineInfo {
  const OrderLineInfo({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPriceFrw,
    this.mode = 'buy',
    this.rentDays,
    this.depositFrw = 0,
    this.sellerName = 'Ramba',
    this.photo,
  });

  final String productId;
  final String name;
  final int quantity;

  /// Buy: the price of one. Rent: the rental fee for all the days.
  final int unitPriceFrw;

  /// `buy`, `rent` or `donate`.
  final String mode;
  final int? rentDays;

  /// Refundable deposit for one, rentals only.
  final int depositFrw;
  final String sellerName;

  /// Full web address of the seller's photo, if there is one.
  final String? photo;

  bool get isRent => mode == 'rent';
  bool get isDonation => mode == 'donate';

  /// What is paid for this line, deposit not included.
  int get totalFrw => quantity * unitPriceFrw;
  int get depositTotalFrw => quantity * depositFrw;

  factory OrderLineInfo.fromJson(Map<String, dynamic> json) => OrderLineInfo(
        productId: json['productId'] as String,
        name: json['name'] as String,
        quantity: (json['quantity'] as num).toInt(),
        unitPriceFrw: (json['unitPriceFrw'] as num).toInt(),
        mode: json['mode'] as String? ?? 'buy',
        rentDays: (json['rentDays'] as num?)?.toInt(),
        depositFrw: (json['depositFrw'] as num?)?.toInt() ?? 0,
        sellerName: json['sellerName'] as String? ?? 'Ramba',
        photo: json['photo'] == null
            ? null
            : apiClient.url(json['photo'] as String),
      );
}

/// One moment in a delivery's story.
class TrackStep {
  const TrackStep(this.state, this.at);

  final ShipmentState state;
  final DateTime? at;
}

/// The part of an order that comes from one seller.
class ShipmentInfo {
  const ShipmentInfo({
    required this.id,
    required this.sellerName,
    required this.deliveryByRamba,
    required this.state,
    this.lineIndexes = const [],
    this.rentEndsAt,
    this.note,
    this.actions = const [],
    this.history = const [],
  });

  final String id;
  final String sellerName;
  final bool deliveryByRamba;
  final ShipmentState state;
  final List<int> lineIndexes;

  /// For rentals: when the item must go back.
  final DateTime? rentEndsAt;
  final String? note;

  /// What the signed-in person may do now, for example `received` or `cancel`.
  final List<String> actions;

  /// Every step so far, oldest first, for the tracking timeline.
  final List<TrackStep> history;

  factory ShipmentInfo.fromJson(Map<String, dynamic> json) => ShipmentInfo(
        id: json['id'] as String,
        sellerName: json['sellerName'] as String? ?? 'Ramba',
        deliveryByRamba: json['deliveryBy'] != 'seller',
        state: ShipmentState.fromApi(json['status'] as String?),
        lineIndexes: [
          for (final i in (json['lineIndexes'] as List<dynamic>? ?? const []))
            (i as num).toInt(),
        ],
        rentEndsAt: DateTime.tryParse(json['rentEndsAt'] as String? ?? '')?.toLocal(),
        note: json['note'] as String?,
        actions: [
          for (final a in (json['actions'] as List<dynamic>? ?? const []))
            a as String,
        ],
        history: [
          for (final h in (json['history'] as List<dynamic>? ?? const []))
            TrackStep(
              ShipmentState.fromApi((h as Map<String, dynamic>)['status'] as String?),
              DateTime.tryParse(h['at'] as String? ?? '')?.toLocal(),
            ),
        ],
      );
}

class OrderResult {
  const OrderResult({
    required this.id,
    required this.state,
    required this.totalFrw,
    required this.itemCount,
    required this.testMode,
    this.reason,
    this.createdAt,
    this.lines = const [],
    this.shipments = const [],
    this.method = 'momo',
    this.address = '',
    this.customerName = '',
    this.phone = '',
  });

  final String id;
  final OrderState state;

  /// Everything paid, refundable deposits included.
  final int totalFrw;
  final int itemCount;

  /// True when the server is not in production, so no real money moves.
  final bool testMode;

  /// Why a payment failed, in plain words.
  final String? reason;

  final DateTime? createdAt;
  final List<OrderLineInfo> lines;
  final List<ShipmentInfo> shipments;

  /// `momo` or `donation`.
  final String method;
  final String address;
  final String customerName;
  final String phone;

  bool get isMomo => method == 'momo';
  bool get isDonation => method == 'donation';

  /// The refundable part of the total.
  int get depositFrw => lines.fold(0, (sum, line) => sum + line.depositTotalFrw);

  /// The lines that belong to [shipment].
  List<OrderLineInfo> linesOf(ShipmentInfo shipment) => [
        for (final i in shipment.lineIndexes)
          if (i >= 0 && i < lines.length) lines[i],
      ];

  factory OrderResult.fromJson(Map<String, dynamic> json) {
    final customer = (json['customer'] as Map<String, dynamic>?) ?? const {};
    return OrderResult(
      id: json['id'] as String,
      state: switch (json['status']) {
        'paid' => OrderState.paid,
        'payment_failed' => OrderState.paymentFailed,
        'confirmed' => OrderState.confirmed,
        'cancelled' => OrderState.cancelled,
        _ => OrderState.pendingPayment,
      },
      totalFrw: (json['totalFrw'] as num).toInt(),
      itemCount: (json['itemCount'] as num).toInt(),
      testMode: json['mode'] != 'production',
      reason: json['reason'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal(),
      lines: [
        for (final line in (json['lines'] as List<dynamic>? ?? const []))
          OrderLineInfo.fromJson(line as Map<String, dynamic>),
      ],
      shipments: [
        for (final s in (json['shipments'] as List<dynamic>? ?? const []))
          ShipmentInfo.fromJson(s as Map<String, dynamic>),
      ],
      method: json['paymentMethod'] as String? ?? 'momo',
      address: customer['address'] as String? ?? '',
      customerName: customer['name'] as String? ?? '',
      phone: customer['phone'] as String? ?? '',
    );
  }
}

/// A problem to show the customer, already in plain words.
typedef OrderException = ApiException;

abstract class OrderService {
  /// Pays with MTN MoMo. Needs a logged-in customer.
  Future<OrderResult> createOrder({
    required List<OrderItem> items,
    required String name,
    required String phone,
    required String address,
  });

  /// An organisation claims a donated item.
  Future<OrderResult> claimDonation({
    required String listingId,
    required String phone,
    required String address,
  });

  Future<OrderResult> fetchOrder(String id);

  /// The logged-in customer's orders, newest first.
  Future<List<OrderResult>> listOrders();

  /// The customer confirms they received something (`received`) or cancels
  /// before it ships (`cancel`). Returns the updated order.
  Future<OrderResult> shipmentAction(
    String orderId,
    String shipmentId,
    String action,
  );
}

/// Talks to the Ramba backend (the `backend` folder).
class HttpOrderService implements OrderService {
  HttpOrderService({this.client});

  final ApiClient? client;

  ApiClient get _api => client ?? apiClient;

  @override
  Future<OrderResult> createOrder({
    required List<OrderItem> items,
    required String name,
    required String phone,
    required String address,
  }) async {
    final json = await _api.send(
      'POST',
      '/api/orders',
      signedIn: true,
      body: {
        'items': [
          for (final item in items)
            {
              'productId': item.productId,
              'quantity': item.quantity,
              if (item.rentDays != null) 'rentDays': item.rentDays,
            },
        ],
        'customer': {'name': name, 'phone': phone, 'address': address},
        'paymentMethod': 'momo',
      },
    );
    return OrderResult.fromJson(json);
  }

  @override
  Future<OrderResult> claimDonation({
    required String listingId,
    required String phone,
    required String address,
  }) async {
    final json = await _api.send(
      'POST',
      '/api/listings/$listingId/claim',
      signedIn: true,
      body: {'phone': phone, 'address': address},
    );
    return OrderResult.fromJson(json);
  }

  @override
  Future<OrderResult> fetchOrder(String id) async {
    final json = await _api.send(
      'GET',
      '/api/orders/$id',
      signedIn: true,
      timeout: const Duration(seconds: 15),
    );
    return OrderResult.fromJson(json);
  }

  @override
  Future<List<OrderResult>> listOrders() async {
    final json = await _api.send(
      'GET',
      '/api/orders',
      signedIn: true,
      timeout: const Duration(seconds: 15),
    );
    return [
      for (final order in json['orders'] as List<dynamic>)
        OrderResult.fromJson(order as Map<String, dynamic>),
    ];
  }

  @override
  Future<OrderResult> shipmentAction(
    String orderId,
    String shipmentId,
    String action,
  ) async {
    final json = await _api.send(
      'POST',
      '/api/orders/$orderId/shipments/$shipmentId/$action',
      signedIn: true,
    );
    return OrderResult.fromJson(json['order'] as Map<String, dynamic>);
  }
}

/// The service the screens use. Tests swap in a fake.
OrderService orderService = HttpOrderService();
