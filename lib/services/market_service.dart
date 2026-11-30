import 'dart:convert';
import 'dart:typed_data';

import '../data/products.dart';
import '../state/session.dart';
import 'api_client.dart';
import 'order_service.dart';

/// Everything needed to post an item.
class NewListing {
  const NewListing({
    required this.kind,
    required this.title,
    required this.description,
    required this.category,
    required this.condition,
    required this.deliveryByRamba,
    required this.district,
    required this.pickupAddress,
    this.priceFrw = 0,
    this.rentPerDayFrw = 0,
    this.depositFrw = 0,
    this.quantity = 1,
    this.photos = const [],
    this.payoutPhone,
  });

  /// What the item is for. A listing has exactly one purpose.
  final ListingKind kind;
  bool get donate => kind == ListingKind.donate;
  final String title;
  final String description;
  final ProductCategory category;

  /// `new`, `like_new`, `good` or `fair`.
  final String condition;
  final bool deliveryByRamba;
  final String district;
  final String pickupAddress;
  final int priceFrw;
  final int rentPerDayFrw;
  final int depositFrw;
  final int quantity;

  /// Paths returned by [MarketService.uploadPhoto].
  final List<String> photos;

  /// Where the seller's money goes, if it is not saved yet.
  final String? payoutPhone;

  Map<String, dynamic> toJson() => {
        'kind': kind.apiName,
        'title': title,
        'description': description,
        'category': category.apiName,
        'condition': condition,
        'delivery': deliveryByRamba ? 'ramba' : 'seller',
        'district': district,
        'pickupAddress': pickupAddress,
        'priceFrw': priceFrw,
        'rentPerDayFrw': rentPerDayFrw,
        'depositFrw': depositFrw,
        'quantity': quantity,
        'photos': photos,
        if (payoutPhone != null && payoutPhone!.isNotEmpty)
          'payoutPhone': payoutPhone,
      };
}

class SaleLine {
  const SaleLine({
    required this.name,
    required this.quantity,
    required this.unitPriceFrw,
    required this.mode,
    this.rentDays,
  });

  final String name;
  final int quantity;
  final int unitPriceFrw;
  final String mode;
  final int? rentDays;

  factory SaleLine.fromJson(Map<String, dynamic> json) => SaleLine(
        name: json['name'] as String,
        quantity: (json['quantity'] as num).toInt(),
        unitPriceFrw: (json['unitPriceFrw'] as num).toInt(),
        mode: json['mode'] as String? ?? 'buy',
        rentDays: (json['rentDays'] as num?)?.toInt(),
      );
}

/// Where to deliver. Shared with a seller only when the seller delivers.
class BuyerInfo {
  const BuyerInfo({required this.name, required this.phone, required this.address});

  final String name;
  final String phone;
  final String address;
}

/// A seller's view of one delivery they have to make.
class SaleInfo {
  const SaleInfo({
    required this.orderId,
    required this.shipmentId,
    required this.state,
    required this.deliveryByRamba,
    required this.lines,
    required this.grossFrw,
    required this.feeFrw,
    required this.netFrw,
    required this.feePercent,
    this.depositFrw = 0,
    this.isDonation = false,
    this.rentEndsAt,
    this.buyer,
    this.actions = const [],
    this.createdAt,
  });

  final String orderId;
  final String shipmentId;
  final ShipmentState state;
  final bool deliveryByRamba;
  final List<SaleLine> lines;

  /// What the buyer pays for the items, before Ramba's share.
  final int grossFrw;

  /// Ramba's share.
  final int feeFrw;

  /// What the seller receives.
  final int netFrw;
  final int feePercent;
  final int depositFrw;
  final bool isDonation;
  final DateTime? rentEndsAt;
  final BuyerInfo? buyer;
  final List<String> actions;
  final DateTime? createdAt;

  bool get isRent => lines.any((l) => l.mode == 'rent');

  factory SaleInfo.fromJson(Map<String, dynamic> json) {
    final buyer = json['buyer'] as Map<String, dynamic>?;
    return SaleInfo(
      orderId: json['orderId'] as String,
      shipmentId: json['shipmentId'] as String,
      state: ShipmentState.fromApi(json['status'] as String?),
      deliveryByRamba: json['deliveryBy'] != 'seller',
      lines: [
        for (final l in (json['lines'] as List<dynamic>? ?? const []))
          SaleLine.fromJson(l as Map<String, dynamic>),
      ],
      grossFrw: (json['grossFrw'] as num?)?.toInt() ?? 0,
      feeFrw: (json['feeFrw'] as num?)?.toInt() ?? 0,
      netFrw: (json['netFrw'] as num?)?.toInt() ?? 0,
      feePercent: (json['feePercent'] as num?)?.toInt() ?? 5,
      depositFrw: (json['depositFrw'] as num?)?.toInt() ?? 0,
      isDonation: json['isDonation'] as bool? ?? false,
      rentEndsAt: DateTime.tryParse(json['rentEndsAt'] as String? ?? '')?.toLocal(),
      buyer: buyer == null
          ? null
          : BuyerInfo(
              name: buyer['name'] as String? ?? '',
              phone: buyer['phone'] as String? ?? '',
              address: buyer['address'] as String? ?? '',
            ),
      actions: [
        for (final a in (json['actions'] as List<dynamic>? ?? const []))
          a as String,
      ],
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal(),
    );
  }
}

/// A seller's money: held by Ramba until delivery, then sent after the fee.
class Earnings {
  const Earnings({
    required this.feePercent,
    required this.onHoldFrw,
    required this.pendingFrw,
    required this.paidFrw,
    this.payoutPhone,
  });

  final int feePercent;

  /// For deliveries not finished yet.
  final int onHoldFrw;

  /// Earned and waiting to be sent by MoMo.
  final int pendingFrw;
  final int paidFrw;
  final String? payoutPhone;

  factory Earnings.fromJson(Map<String, dynamic> json) => Earnings(
        feePercent: (json['feePercent'] as num?)?.toInt() ?? 5,
        onHoldFrw: (json['onHoldFrw'] as num?)?.toInt() ?? 0,
        pendingFrw: (json['pendingFrw'] as num?)?.toInt() ?? 0,
        paidFrw: (json['paidFrw'] as num?)?.toInt() ?? 0,
        payoutPhone: json['payoutPhone'] as String?,
      );
}

/// What is a fair price for an item like this. Comes from the server so the
/// rules live in one place.
class PriceGuide {
  const PriceGuide({
    required this.minFrw,
    required this.maxFrw,
    required this.suggestedMinFrw,
    required this.suggestedMaxFrw,
    this.depositMinDays = 2,
    this.depositMaxDays = 15,
    this.depositSuggestedDays = 8,
    this.depositMaxFrw = 500000,
    this.feePercent = 5,
  });

  /// Lowest and highest price accepted (per day when renting).
  final int minFrw;
  final int maxFrw;

  /// The usual range, shown as a hint.
  final int suggestedMinFrw;
  final int suggestedMaxFrw;
  final int depositMinDays;
  final int depositMaxDays;
  final int depositSuggestedDays;
  final int depositMaxFrw;
  final int feePercent;

  /// A sensible deposit for a daily price.
  int suggestedDeposit(int perDay) =>
      (perDay * depositSuggestedDays).clamp(0, depositMaxFrw);

  int minDeposit(int perDay) => perDay * depositMinDays;
  int maxDeposit(int perDay) {
    final most = perDay * depositMaxDays;
    final cap = most > depositMaxFrw ? depositMaxFrw : most;
    return cap < minDeposit(perDay) ? minDeposit(perDay) : cap;
  }

  /// What the seller receives after Ramba's share.
  int sellerReceives(int price) => price - (price * feePercent / 100).round();

  factory PriceGuide.fromJson(Map<String, dynamic> json) {
    final rule = json['depositRule'] as Map<String, dynamic>?;
    return PriceGuide(
      minFrw: (json['minFrw'] as num).toInt(),
      maxFrw: (json['maxFrw'] as num).toInt(),
      suggestedMinFrw: (json['suggestedMinFrw'] as num).toInt(),
      suggestedMaxFrw: (json['suggestedMaxFrw'] as num).toInt(),
      depositMinDays: (rule?['minDays'] as num?)?.toInt() ?? 2,
      depositMaxDays: (rule?['maxDays'] as num?)?.toInt() ?? 15,
      depositSuggestedDays: (rule?['suggestedDays'] as num?)?.toInt() ?? 8,
      depositMaxFrw: (rule?['maxFrw'] as num?)?.toInt() ?? 500000,
      feePercent: (json['feePercent'] as num?)?.toInt() ?? 5,
    );
  }
}

/// One rating and comment from someone who really bought or rented the item.
class Review {
  const Review({
    required this.name,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String name;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        name: json['name'] as String? ?? 'Buyer',
        rating: (json['rating'] as num).toInt(),
        comment: json['comment'] as String? ?? '',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class ReviewList {
  const ReviewList({
    this.average = 0,
    this.count = 0,
    this.reviews = const [],
  });

  final double average;
  final int count;
  final List<Review> reviews;
}

/// An order update from the server, shown in the bell.
class OrderNotice {
  const OrderNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    required this.orderId,
    required this.seller,
  });

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final String orderId;

  /// True when it is about something the signed-in person sells.
  final bool seller;

  factory OrderNotice.fromJson(Map<String, dynamic> json) => OrderNotice(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
        orderId: json['orderId'] as String? ?? '',
        seller: json['role'] == 'seller',
      );
}

/// Listings, selling and organisations. Talks to the Ramba backend.
abstract class MarketService {
  /// Reviews for an item (an empty list when there are none or offline).
  Future<ReviewList> fetchReviews(String listingId);

  /// Rates an item the signed-in person has received. Sending again edits it.
  Future<void> submitReview(String listingId, int rating, String comment);

  /// Order updates for the signed-in person, newest first.
  Future<List<OrderNotice>> fetchNotifications();

  /// The fair price range for [kind] (sale or rent). Null when it cannot be
  /// loaded, in which case the server still checks the price when posting.
  Future<PriceGuide?> priceGuide({
    required ListingKind kind,
    required ProductCategory category,
    required String condition,
  });

  /// Every item for sale, rent or donation.
  Future<List<Product>> fetchListings();

  /// The signed-in person's own items.
  Future<List<Product>> myListings();

  /// Uploads a photo and returns its path for [NewListing.photos].
  Future<String> uploadPhoto(Uint8List bytes);

  Future<Product> createListing(NewListing listing);
  Future<void> removeListing(String id);

  /// Deliveries the signed-in person has to make as a seller.
  Future<List<SaleInfo>> listSales();

  /// `accept`, `decline`, `dispatch` or `returned`.
  Future<SaleInfo> saleAction(
    String orderId,
    String shipmentId,
    String action, {
    String? reason,
  });

  Future<Earnings> earnings();

  /// Registers the signed-in account as an organisation.
  Future<OrgResult> registerOrganisation({
    required String name,
    required String kind,
    String? registrationNumber,
  });
}

class OrgResult {
  const OrgResult({required this.name, required this.kind, required this.verified});

  final String name;
  final String kind;
  final bool verified;
}

class HttpMarketService implements MarketService {
  HttpMarketService({this.client});

  final ApiClient? client;
  ApiClient get _api => client ?? apiClient;

  @override
  Future<ReviewList> fetchReviews(String listingId) async {
    try {
      final json = await _api.send(
        'GET',
        '/api/listings/$listingId/reviews',
        timeout: const Duration(seconds: 8),
      );
      return ReviewList(
        average: (json['average'] as num?)?.toDouble() ?? 0,
        count: (json['count'] as num?)?.toInt() ?? 0,
        reviews: [
          for (final r in json['reviews'] as List<dynamic>? ?? const [])
            Review.fromJson(r as Map<String, dynamic>),
        ],
      );
    } on Object {
      return const ReviewList();
    }
  }

  @override
  Future<void> submitReview(String listingId, int rating, String comment) async {
    await _api.send(
      'POST',
      '/api/listings/$listingId/reviews',
      signedIn: true,
      body: {'rating': rating, 'comment': comment},
    );
  }

  @override
  Future<List<OrderNotice>> fetchNotifications() async {
    final json = await _api.send(
      'GET',
      '/api/notifications',
      signedIn: true,
      timeout: const Duration(seconds: 10),
    );
    return [
      for (final n in json['notifications'] as List<dynamic>)
        OrderNotice.fromJson(n as Map<String, dynamic>),
    ];
  }

  @override
  Future<PriceGuide?> priceGuide({
    required ListingKind kind,
    required ProductCategory category,
    required String condition,
  }) async {
    if (kind == ListingKind.donate) return null;
    try {
      final json = await _api.send(
        'GET',
        '/api/pricing-guide?kind=${kind.apiName}&category=${category.apiName}'
        '&condition=$condition',
        timeout: const Duration(seconds: 8),
      );
      return PriceGuide.fromJson(json['guide'] as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  @override
  Future<List<Product>> fetchListings() async {
    final json = await _api.send(
      'GET',
      '/api/listings',
      signedIn: session.signedIn,
      timeout: const Duration(seconds: 10),
    );
    return [
      for (final l in json['listings'] as List<dynamic>)
        Product.fromJson(l as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<Product>> myListings() async {
    final json = await _api.send('GET', '/api/listings/mine', signedIn: true);
    return [
      for (final l in json['listings'] as List<dynamic>)
        Product.fromJson(l as Map<String, dynamic>),
    ];
  }

  @override
  Future<String> uploadPhoto(Uint8List bytes) async {
    final json = await _api.send(
      'POST',
      '/api/uploads',
      signedIn: true,
      timeout: const Duration(seconds: 60),
      body: {'data': base64Encode(bytes)},
    );
    return json['url'] as String;
  }

  @override
  Future<Product> createListing(NewListing listing) async {
    final json = await _api.send(
      'POST',
      '/api/listings',
      signedIn: true,
      body: listing.toJson(),
    );
    return Product.fromJson(json['listing'] as Map<String, dynamic>);
  }

  @override
  Future<void> removeListing(String id) async {
    await _api.send('POST', '/api/listings/$id/remove', signedIn: true);
  }

  @override
  Future<List<SaleInfo>> listSales() async {
    final json = await _api.send(
      'GET',
      '/api/sales',
      signedIn: true,
      timeout: const Duration(seconds: 15),
    );
    return [
      for (final s in json['sales'] as List<dynamic>)
        SaleInfo.fromJson(s as Map<String, dynamic>),
    ];
  }

  @override
  Future<SaleInfo> saleAction(
    String orderId,
    String shipmentId,
    String action, {
    String? reason,
  }) async {
    final json = await _api.send(
      'POST',
      '/api/orders/$orderId/shipments/$shipmentId/$action',
      signedIn: true,
      body: {'reason': ?reason},
    );
    return SaleInfo.fromJson(json['sale'] as Map<String, dynamic>);
  }

  @override
  Future<Earnings> earnings() async {
    final json = await _api.send(
      'GET',
      '/api/earnings',
      signedIn: true,
      timeout: const Duration(seconds: 15),
    );
    return Earnings.fromJson(json);
  }

  @override
  Future<OrgResult> registerOrganisation({
    required String name,
    required String kind,
    String? registrationNumber,
  }) async {
    final json = await _api.send(
      'POST',
      '/api/org/register',
      signedIn: true,
      body: {
        'name': name,
        'kind': kind,
        if (registrationNumber != null && registrationNumber.isNotEmpty)
          'registrationNumber': registrationNumber,
      },
    );
    final org = json['org'] as Map<String, dynamic>;
    return OrgResult(
      name: org['name'] as String,
      kind: org['kind'] as String,
      verified: org['status'] == 'verified',
    );
  }
}

/// The service the screens use. Tests swap in a fake.
MarketService marketService = HttpMarketService();
