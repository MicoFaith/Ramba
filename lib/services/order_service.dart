import 'api_client.dart';

/// Where an order stands.
enum OrderState {
  /// Waiting for the customer to approve the MoMo payment on their phone.
  pendingPayment,

  /// MTN confirmed the money.
  paid,

  /// Declined, cancelled or timed out. The customer can try again.
  paymentFailed,

  /// Pay on handover: nothing to wait for.
  confirmed,
}

/// One product and how many, as sent to the server. The server looks up the
/// price itself, so the app never decides what is charged.
class OrderItem {
  const OrderItem(this.productId, this.quantity);

  final String productId;
  final int quantity;
}

/// One line of an order as the server saved it.
class OrderLineInfo {
  const OrderLineInfo({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPriceFrw,
  });

  final String productId;
  final String name;
  final int quantity;
  final int unitPriceFrw;

  int get totalFrw => quantity * unitPriceFrw;

  factory OrderLineInfo.fromJson(Map<String, dynamic> json) => OrderLineInfo(
        productId: json['productId'] as String,
        name: json['name'] as String,
        quantity: (json['quantity'] as num).toInt(),
        unitPriceFrw: (json['unitPriceFrw'] as num).toInt(),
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
    this.method = 'momo',
    this.address = '',
    this.customerName = '',
    this.phone = '',
  });

  final String id;
  final OrderState state;
  final int totalFrw;
  final int itemCount;

  /// True when the server is not in production, so no real money moves.
  final bool testMode;

  /// Why a payment failed, in plain words.
  final String? reason;

  final DateTime? createdAt;
  final List<OrderLineInfo> lines;

  /// `momo` or `cash`.
  final String method;
  final String address;
  final String customerName;
  final String phone;

  bool get isMomo => method == 'momo';

  factory OrderResult.fromJson(Map<String, dynamic> json) {
    final customer = (json['customer'] as Map<String, dynamic>?) ?? const {};
    return OrderResult(
      id: json['id'] as String,
      state: switch (json['status']) {
        'paid' => OrderState.paid,
        'payment_failed' => OrderState.paymentFailed,
        'confirmed' => OrderState.confirmed,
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
  /// [method] is `momo` or `cash`. Needs a logged-in customer.
  Future<OrderResult> createOrder({
    required List<OrderItem> items,
    required String name,
    required String phone,
    required String address,
    required String method,
  });

  Future<OrderResult> fetchOrder(String id);

  /// The logged-in customer's orders, newest first.
  Future<List<OrderResult>> listOrders();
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
    required String method,
  }) async {
    final json = await _api.send(
      'POST',
      '/api/orders',
      signedIn: true,
      body: {
        'items': [
          for (final item in items)
            {'productId': item.productId, 'quantity': item.quantity},
        ],
        'customer': {'name': name, 'phone': phone, 'address': address},
        'paymentMethod': method,
      },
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
}

/// The service the screens use. Tests swap in a fake.
OrderService orderService = HttpOrderService();
