import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ramba/services/api_client.dart';
import 'package:ramba/services/order_service.dart';
import 'package:ramba/state/session.dart';

// The JSON below has the same shape as what the real backend returns.
const _pending = '{"id":"RMB-75758","status":"pending_payment","totalFrw":210000,'
    '"paymentMethod":"momo","itemCount":3,"reason":null,"mode":"mock",'
    '"createdAt":"2026-11-27T10:15:00.000Z",'
    '"lines":[{"productId":"lamu-armchair","name":"Lamu Armchair","quantity":1,"unitPriceFrw":120000},'
    '{"productId":"rubavu-chair","name":"Rubavu Chair","quantity":2,"unitPriceFrw":45000}],'
    '"customer":{"name":"Faith Mico","phone":"0788123456","address":"Kimironko, KG 11 Ave"}}';

HttpOrderService _service(MockClient client) => HttpOrderService(
      client: ApiClient(client: client, baseUrl: 'http://api.test'),
    );

void main() {
  setUp(() {
    session.signIn(
      'token-123',
      const AccountUser(id: 'u1', name: 'Faith Mico', email: 'faith@gmail.com'),
    );
  });
  tearDown(session.signOut);

  test('createOrder sends product ids and quantities, never prices', () async {
    late Map<String, dynamic> sent;
    final service = _service(
      MockClient((request) async {
        expect(request.url.toString(), 'http://api.test/api/orders');
        expect(request.headers['Authorization'], 'Bearer token-123');
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(_pending, 201);
      }),
    );

    final order = await service.createOrder(
      items: const [OrderItem('lamu-armchair', 1), OrderItem('rubavu-chair', 2)],
      name: 'Faith Mico',
      phone: '788123456',
      address: 'Kimironko, KG 11 Ave',
    );

    expect(sent['paymentMethod'], 'momo');
    expect(sent['items'], [
      {'productId': 'lamu-armchair', 'quantity': 1},
      {'productId': 'rubavu-chair', 'quantity': 2},
    ]);
    expect(jsonEncode(sent).contains('price'), isFalse);
    expect(order.id, 'RMB-75758');
    expect(order.state, OrderState.pendingPayment);
    expect(order.totalFrw, 210000);
    expect(order.itemCount, 3);
    expect(order.testMode, isTrue);
    expect(order.lines.map((l) => l.name), ['Lamu Armchair', 'Rubavu Chair']);
    expect(order.lines.last.totalFrw, 90000);
    expect(order.address, 'Kimironko, KG 11 Ave');
    expect(order.createdAt, isNotNull);
  });

  test('fetchOrder sends the login and reads a paid order', () async {
    final service = _service(
      MockClient((request) async {
        expect(request.url.path, '/api/orders/RMB-75758');
        expect(request.headers['Authorization'], 'Bearer token-123');
        return http.Response(_pending.replaceAll('pending_payment', 'paid'), 200);
      }),
    );
    final order = await service.fetchOrder('RMB-75758');
    expect(order.state, OrderState.paid);
  });

  test('listOrders reads the history', () async {
    final service = _service(
      MockClient((request) async {
        expect(request.url.path, '/api/orders');
        return http.Response('{"orders":[$_pending,$_pending]}', 200);
      }),
    );
    final orders = await service.listOrders();
    expect(orders, hasLength(2));
    expect(orders.first.id, 'RMB-75758');
  });

  test('a failed payment carries its reason', () async {
    final service = _service(
      MockClient(
        (_) async => http.Response(
          _pending
              .replaceAll('pending_payment', 'payment_failed')
              .replaceAll('"reason":null', '"reason":"Declined"'),
          200,
        ),
      ),
    );
    final order = await service.fetchOrder('RMB-75758');
    expect(order.state, OrderState.paymentFailed);
    expect(order.reason, 'Declined');
  });

  test('server errors become plain messages', () async {
    final service = _service(
      MockClient(
        (_) async => http.Response('{"error":"MTN MoMo needs an MTN number."}', 400),
      ),
    );
    expect(
      () => service.createOrder(
        items: const [OrderItem('lamu-armchair', 1)],
        name: 'Faith Mico',
        phone: '732123456',
        address: 'Kimironko',
      ),
      throwsA(
        isA<OrderException>().having(
          (e) => e.message,
          'message',
          'MTN MoMo needs an MTN number.',
        ),
      ),
    );
  });

  test('no connection gives a friendly message', () async {
    final service = _service(
      MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(
      () => service.fetchOrder('RMB-1'),
      throwsA(
        isA<OrderException>().having(
          (e) => e.message,
          'message',
          contains('could not reach the server'),
        ),
      ),
    );
  });

  test('an expired login ends the session and tells the app', () async {
    final before = sessionExpired.value;
    final service = _service(
      MockClient(
        (_) async => http.Response(
          '{"error":"Please log in again.","code":"unauthorized"}',
          401,
        ),
      ),
    );
    await expectLater(service.listOrders(), throwsA(isA<ApiException>()));
    expect(session.signedIn, isFalse);
    expect(sessionExpired.value, before + 1);
  });

  const rented = '{"id":"RMB-90001","status":"paid","totalFrw":35000,'
      '"paymentMethod":"momo","itemCount":1,"reason":null,"mode":"mock",'
      '"createdAt":"2026-11-27T10:15:00.000Z",'
      '"lines":[{"productId":"L-123456","name":"Oak table","quantity":1,'
      '"unitPriceFrw":15000,"mode":"rent","rentDays":3,"depositFrw":20000,'
      '"sellerName":"Sandrine","photo":"/uploads/a.png"}],'
      '"customer":{"name":"Faith Mico","phone":"0788123456","address":"Kimironko"},'
      '"shipments":[{"id":"RMB-90001-1","sellerName":"Sandrine","deliveryBy":"seller",'
      '"status":"on_the_way","lineIndexes":[0],"rentEndsAt":null,"note":null,'
      '"actions":["received"],'
      '"history":[{"status":"awaiting_seller","at":"2026-11-27T10:16:00.000Z"},'
      '{"status":"on_the_way","at":"2026-11-27T12:00:00.000Z"}]}]}';

  test('createOrder sends rent days for a rental', () async {
    late Map<String, dynamic> sent;
    final service = _service(
      MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(rented, 201);
      }),
    );
    await service.createOrder(
      items: const [OrderItem('L-123456', 1, rentDays: 3)],
      name: 'Faith Mico',
      phone: '788123456',
      address: 'Kimironko',
    );
    expect(sent['items'], [
      {'productId': 'L-123456', 'quantity': 1, 'rentDays': 3},
    ]);
  });

  test('an order reads its rental, deposit and delivery steps', () async {
    final service = _service(MockClient((_) async => http.Response(rented, 200)));
    final order = await service.fetchOrder('RMB-90001');
    final line = order.lines.single;
    expect(line.isRent, isTrue);
    expect(line.rentDays, 3);
    expect(line.depositFrw, 20000);
    expect(line.photo, endsWith('/uploads/a.png'));
    expect(line.photo, startsWith('http'));
    expect(order.depositFrw, 20000);

    final shipment = order.shipments.single;
    expect(shipment.state, ShipmentState.onTheWay);
    expect(shipment.deliveryByRamba, isFalse);
    expect(shipment.actions, ['received']);
    expect(shipment.history.map((s) => s.state), [
      ShipmentState.awaitingSeller,
      ShipmentState.onTheWay,
    ]);
    expect(shipment.history.last.at, isNotNull);
    expect(order.linesOf(shipment), [line]);
  });

  test('confirming receipt and claiming a donation use the right addresses',
      () async {
    final paths = <String>[];
    final service = _service(
      MockClient((request) async {
        paths.add('${request.method} ${request.url.path}');
        if (request.url.path.endsWith('/claim')) {
          return http.Response(
            rented.replaceAll('"momo"', '"donation"'),
            201,
          );
        }
        return http.Response('{"order":$rented}', 200);
      }),
    );
    final updated =
        await service.shipmentAction('RMB-90001', 'RMB-90001-1', 'received');
    expect(updated.id, 'RMB-90001');
    final claim = await service.claimDonation(
      listingId: 'L-555555',
      phone: '788123456',
      address: 'GS Kicukiro',
    );
    expect(claim.isDonation, isTrue);
    expect(paths, [
      'POST /api/orders/RMB-90001/shipments/RMB-90001-1/received',
      'POST /api/listings/L-555555/claim',
    ]);
  });
}
