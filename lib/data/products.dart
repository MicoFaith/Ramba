import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import '../state/listings.dart';
import '../utils/format.dart';

/// Categories shown as chips and sections on the home screen.
enum ProductCategory {
  livingRoom('Living Room', Icons.weekend_outlined, 'living_room'),
  bedroom('Bedroom', Icons.bed_outlined, 'bedroom'),
  dining('Dining', Icons.table_restaurant_outlined, 'dining'),
  storage('Storage', Icons.kitchen_outlined, 'storage'),
  equipment('Equipment', Icons.handyman_outlined, 'equipment');

  const ProductCategory(this.label, this.icon, this.apiName);

  final String label;
  final IconData icon;

  /// How the server names it.
  final String apiName;

  static ProductCategory fromApi(String? name) => values.firstWhere(
        (c) => c.apiName == name,
        orElse: () => ProductCategory.livingRoom,
      );
}

/// Every item is for one thing only. `sale` items can be bought, `rent` items
/// can be rented by the day, and `donate` items are free: only registered
/// organisations can claim them.
enum ListingKind {
  sale('sale'),
  rent('rent'),
  donate('donate');

  const ListingKind(this.apiName);

  /// How the server names it.
  final String apiName;

  static ListingKind fromApi(String? name) => values.firstWhere(
        (k) => k.apiName == name,
        orElse: () => ListingKind.sale,
      );
}

/// How used an item is, for example "Like new".
String conditionLabel(String condition) => switch (condition) {
      'like_new' => 'Like new',
      'good' => 'Good',
      'fair' => 'Fair',
      _ => 'New',
    };

/// An item on the marketplace. [imageAsset] is a photo bundled with the app,
/// [photos] are photos uploaded by sellers. With neither, a tidy placeholder is
/// shown. Videos are found by product id, see `VideoLibrary`.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.type,
    required this.category,
    required this.priceFrw,
    required this.description,
    this.rating = 0,
    this.reviews = 0,
    this.tag,
    this.imageAsset,
    this.kind = ListingKind.sale,
    this.rentPerDayFrw = 0,
    this.depositFrw = 0,
    this.deliveryByRamba = true,
    this.district = 'Kigali',
    this.sellerName = 'Ramba',
    this.photos = const [],
    this.available = true,
    this.condition = 'new',
    this.isMine = false,
  });

  final String id;
  final String name;

  /// What it is, for example "Armchairs".
  final String type;
  final ProductCategory category;

  /// Price to buy. 0 means it cannot be bought.
  final int priceFrw;
  final double rating;
  final int reviews;
  final String description;

  /// A small label such as "New" or "Popular".
  final String? tag;
  final String? imageAsset;

  final ListingKind kind;

  /// Price per day to rent. 0 means it cannot be rented.
  final int rentPerDayFrw;

  /// Refundable deposit taken with a rental.
  final int depositFrw;

  /// True when Ramba's team delivers, false when the seller does.
  final bool deliveryByRamba;
  final String district;
  final String sellerName;

  /// Full web addresses of photos uploaded by the seller.
  final List<String> photos;
  final bool available;
  final String condition;
  final bool isMine;

  bool get isDonation => kind == ListingKind.donate;
  bool get canBuy => kind == ListingKind.sale && priceFrw > 0;
  bool get canRent => kind == ListingKind.rent && rentPerDayFrw > 0;
  bool get soldByRamba => sellerName == 'Ramba';

  /// The number used when sorting by price. Rentals count as a month of rent,
  /// so they sit sensibly among items for sale.
  int get sortPrice => canBuy ? priceFrw : rentPerDayFrw * 30;

  /// The label shown on cards: what you can do with it.
  String? get badge {
    if (isDonation) return 'Free';
    if (canRent) return 'For rent';
    return tag;
  }

  /// The main price line on cards, for example "FRW 120,000" or "FRW 6,000 / day".
  String get priceLabel {
    if (isDonation) return 'Free';
    if (canBuy) return formatFrw(priceFrw);
    return '${formatFrw(rentPerDayFrw)} / day';
  }

  Product withSeed(Product seed) => Product(
        id: id,
        name: name,
        type: seed.type,
        category: category,
        priceFrw: priceFrw,
        description: description,
        rating: rating,
        reviews: reviews,
        tag: seed.tag,
        imageAsset: seed.imageAsset,
        kind: kind,
        rentPerDayFrw: rentPerDayFrw,
        depositFrw: depositFrw,
        deliveryByRamba: deliveryByRamba,
        district: district,
        sellerName: sellerName,
        photos: photos,
        available: available,
        condition: condition,
        isMine: isMine,
      );

  factory Product.fromJson(Map<String, dynamic> json) {
    final category = ProductCategory.fromApi(json['category'] as String?);
    return Product(
      id: json['id'] as String,
      name: json['title'] as String,
      type: category.label,
      category: category,
      priceFrw: (json['priceFrw'] as num?)?.toInt() ?? 0,
      description: json['description'] as String? ?? '',
      kind: ListingKind.fromApi(json['kind'] as String?),
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviews: (json['reviewCount'] as num?)?.toInt() ?? 0,
      rentPerDayFrw: (json['rentPerDayFrw'] as num?)?.toInt() ?? 0,
      depositFrw: (json['depositFrw'] as num?)?.toInt() ?? 0,
      deliveryByRamba: json['delivery'] != 'seller',
      district: json['district'] as String? ?? 'Kigali',
      sellerName: json['sellerName'] as String? ?? 'Ramba',
      photos: [
        for (final photo in (json['photos'] as List<dynamic>? ?? const []))
          apiClient.url(photo as String),
      ],
      available: json['available'] as bool? ?? true,
      condition: json['condition'] as String? ?? 'new',
      isMine: json['isMine'] as bool? ?? false,
    );
  }
}

/// The items shown right now: the server's listings, or the built-in ones
/// before they arrive (or when offline).
List<Product> get catalog => listings.items;

/// Finds an item by id, or null if it is gone.
Product? productById(String id) {
  for (final product in [...catalog, ...seedCatalog]) {
    if (product.id == id) return product;
  }
  return null;
}

/// Ramba's own items. They are also the offline fallback, and give the server's
/// matching items their photos.
const List<Product> seedCatalog = [
  Product(
    id: 'lamu-armchair',
    name: 'Lamu Armchair',
    type: 'Armchairs',
    category: ProductCategory.livingRoom,
    priceFrw: 120000,
    description:
        'A deep, soft armchair in green upholstery on slim legs. '
        'Comfortable for reading corners and living rooms.',
    imageAsset: 'assets/images/products/lamu-armchair.jpg',
  ),
  Product(
    id: 'kivu-sideboard',
    name: 'Kivu Sideboard',
    type: 'Sideboards',
    category: ProductCategory.storage,
    priceFrw: 250000,
    description:
        'A solid wood sideboard with woven rattan doors and two roomy '
        'shelves inside. Keeps dining rooms and halls tidy.',
    imageAsset: 'assets/images/products/kivu-sideboard.jpg',
  ),
  Product(
    id: 'nyungwe-coffee-table',
    name: 'Nyungwe Coffee Table',
    type: 'Coffee tables',
    category: ProductCategory.livingRoom,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 4000,
    depositFrw: 30000,
    description:
        'A low wooden coffee table with a lower shelf for magazines and '
        'baskets. Sturdy and easy to move.',
    imageAsset: 'assets/images/products/nyungwe-coffee-table.jpg',
  ),
  Product(
    id: 'gisenyi-sofa',
    name: 'Gisenyi Sofa',
    type: 'Sofas',
    category: ProductCategory.livingRoom,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 12000,
    depositFrw: 100000,
    description:
        'A three-seat sofa with a washable linen cover and slim wooden '
        'legs. Seats the whole family.',
    imageAsset: 'assets/images/products/gisenyi-sofa.jpg',
  ),
  Product(
    id: 'huye-bed-frame',
    name: 'Huye Bed Frame',
    type: 'Beds',
    category: ProductCategory.bedroom,
    priceFrw: 310000,
    description:
        'A double bed frame in light oak with a slatted headboard. '
        'Assembles with a few bolts and no special tools.',
    imageAsset: 'assets/images/products/huye-bed-frame.jpg',
  ),
  Product(
    id: 'nyabarongo-bedside-table',
    name: 'Nyabarongo Bedside Table',
    type: 'Bedside tables',
    category: ProductCategory.bedroom,
    priceFrw: 55000,
    description:
        'A small bedside table with one drawer for chargers, glasses and '
        'books, and room on top for a lamp.',
    imageAsset: 'assets/images/products/nyabarongo-bedside-table.jpg',
  ),
  Product(
    id: 'karisimbi-dresser',
    name: 'Karisimbi Dresser',
    type: 'Dressers',
    category: ProductCategory.bedroom,
    priceFrw: 220000,
    description:
        'A wide six-drawer dresser in light oak with smooth-running '
        'drawers. Plenty of space for folded clothes.',
    imageAsset: 'assets/images/products/karisimbi-dresser.jpg',
  ),
  Product(
    id: 'akagera-table',
    name: 'Akagera Table',
    type: 'Dining tables',
    category: ProductCategory.dining,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 8000,
    depositFrw: 60000,
    description:
        'A solid oak dining table that seats four to six people. A strong '
        'surface for family meals and homework.',
    imageAsset: 'assets/images/products/akagera-table.jpg',
  ),
  Product(
    id: 'rubavu-chair',
    name: 'Rubavu Chair',
    type: 'Dining chairs',
    category: ProductCategory.dining,
    priceFrw: 45000,
    description:
        'A light oak dining chair with a curved back and woven seat. '
        'Light enough to move, strong enough for daily use.',
    imageAsset: 'assets/images/products/rubavu-chair.jpg',
  ),
  Product(
    id: 'muhazi-bench',
    name: 'Muhazi Bench',
    type: 'Benches',
    category: ProductCategory.dining,
    priceFrw: 90000,
    description:
        'A long white-framed bench with a padded seat. Tucks under the '
        'table to save space.',
    imageAsset: 'assets/images/products/muhazi-bench.jpg',
  ),
  Product(
    id: 'musanze-wardrobe',
    name: 'Musanze Wardrobe',
    type: 'Wardrobes',
    category: ProductCategory.storage,
    priceFrw: 280000,
    description:
        'A tall two-door wardrobe with a hanging rail and shelves. '
        'Doors close softly and stay shut.',
    imageAsset: 'assets/images/products/musanze-wardrobe.jpg',
  ),
  Product(
    id: 'ruhondo-bookshelf',
    name: 'Ruhondo Bookshelf',
    type: 'Bookshelves',
    category: ProductCategory.storage,
    priceFrw: 95000,
    description:
        'An open five-shelf bookcase in oak. Good for books, plants and '
        'storage baskets.',
    imageAsset: 'assets/images/products/ruhondo-bookshelf.jpg',
  ),

  // More from Ramba. These show a tidy illustration until a photo is added to
  // assets/images/products/ and named here with `imageAsset`.
  Product(
    id: 'kigali-tv-stand',
    name: 'Kigali TV Stand',
    type: 'TV stands',
    category: ProductCategory.livingRoom,
    priceFrw: 65000,
    description:
        'A low wooden TV stand with two open shelves and a cable hole. '
        'Fits TVs up to 50 inches.',
  ),
  Product(
    id: 'nyamirambo-rug',
    name: 'Nyamirambo Woven Rug',
    type: 'Rugs',
    category: ProductCategory.livingRoom,
    priceFrw: 35000,
    description:
        'A hand-woven floor rug, 2 by 3 metres. Warm underfoot and easy to '
        'shake clean.',
  ),
  Product(
    id: 'rusizi-side-table',
    name: 'Rusizi Side Table',
    type: 'Side tables',
    category: ProductCategory.livingRoom,
    priceFrw: 40000,
    description:
        'A small round side table that sits beside a sofa. Holds a lamp and '
        'a cup of tea.',
  ),
  Product(
    id: 'gasabo-mattress',
    name: 'Gasabo Foam Mattress',
    type: 'Mattresses',
    category: ProductCategory.bedroom,
    priceFrw: 120000,
    description:
        'A queen-size foam mattress, 15 cm thick, with a washable cover. '
        'Firm and comfortable.',
  ),
  Product(
    id: 'kicukiro-bunk-bed',
    name: 'Kicukiro Bunk Bed',
    type: 'Beds',
    category: ProductCategory.bedroom,
    priceFrw: 260000,
    description:
        'A strong steel bunk bed with a ladder and safety rail. Sleeps two '
        'children. Mattresses sold separately.',
  ),
  Product(
    id: 'bugesera-dining-set',
    name: 'Bugesera Dining Set',
    type: 'Dining sets',
    category: ProductCategory.dining,
    priceFrw: 220000,
    description:
        'A dining table with six matching chairs. Seats the whole family.',
  ),
  Product(
    id: 'rwamagana-bar-stool',
    name: 'Rwamagana Bar Stool',
    type: 'Stools',
    category: ProductCategory.dining,
    priceFrw: 30000,
    description:
        'A tall wooden stool with a footrest. Good for kitchen counters and '
        'bars.',
  ),
  Product(
    id: 'kayonza-filing-cabinet',
    name: 'Kayonza Filing Cabinet',
    type: 'Cabinets',
    category: ProductCategory.storage,
    priceFrw: 95000,
    description:
        'A four-drawer steel filing cabinet with a lock. Keeps office papers '
        'safe and tidy.',
  ),
  Product(
    id: 'nyanza-shoe-rack',
    name: 'Nyanza Shoe Rack',
    type: 'Shoe racks',
    category: ProductCategory.storage,
    priceFrw: 25000,
    description:
        'A slim wooden shoe rack with four tiers. Holds about eight pairs by '
        'the door.',
  ),
  Product(
    id: 'muhanga-kitchen-cabinet',
    name: 'Muhanga Kitchen Cabinet',
    type: 'Cabinets',
    category: ProductCategory.storage,
    priceFrw: 150000,
    description:
        'A tall kitchen cabinet with two doors and three shelves for plates, '
        'pots and food.',
  ),
  Product(
    id: 'huye-school-desk',
    name: 'Huye School Desk Set',
    type: 'School furniture',
    category: ProductCategory.equipment,
    priceFrw: 45000,
    description:
        'A desk and bench for two students. Strong wood and steel, used in '
        'many schools.',
  ),
  Product(
    id: 'nyarugenge-office-desk',
    name: 'Nyarugenge Office Desk',
    type: 'Office desks',
    category: ProductCategory.equipment,
    priceFrw: 130000,
    description:
        'A wide office desk with three drawers. Room for a laptop, papers '
        'and a lamp.',
  ),
  Product(
    id: 'gisozi-office-chair',
    name: 'Gisozi Office Chair',
    type: 'Office chairs',
    category: ProductCategory.equipment,
    priceFrw: 70000,
    description:
        'A comfortable swivel office chair with a back rest and adjustable '
        'height.',
  ),
  Product(
    id: 'event-chairs',
    name: 'Event Chairs (each)',
    type: 'Event hire',
    category: ProductCategory.equipment,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 500,
    depositFrw: 3000,
    description:
        'Stackable plastic chairs for weddings, meetings and parties. Rent '
        'as many as you need.',
  ),
  Product(
    id: 'banquet-table',
    name: 'Banquet Table',
    type: 'Event hire',
    category: ProductCategory.equipment,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 3000,
    depositFrw: 20000,
    description:
        'A folding banquet table that seats eight. Easy to carry and set up.',
  ),
  Product(
    id: 'canopy-tent',
    name: 'Canopy Tent 3 x 3 m',
    type: 'Event hire',
    category: ProductCategory.equipment,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 15000,
    depositFrw: 80000,
    description:
        'A steel-frame event tent with a waterproof roof. Shades about '
        'twenty people.',
  ),
  Product(
    id: 'pa-speaker',
    name: 'PA Speaker System',
    type: 'Event hire',
    category: ProductCategory.equipment,
    priceFrw: 0,
    kind: ListingKind.rent,
    rentPerDayFrw: 25000,
    depositFrw: 150000,
    description:
        'Two speakers, a microphone and a small mixer. Loud and clear for '
        'events up to 150 people.',
  ),
  Product(
    id: 'donated-school-chairs',
    name: 'Used School Chairs',
    type: 'School furniture',
    category: ProductCategory.equipment,
    priceFrw: 0,
    kind: ListingKind.donate,
    description:
        'Sturdy chairs given by a school that upgraded. Free for schools, '
        'churches and charities.',
  ),
  Product(
    id: 'donated-wooden-desks',
    name: 'Old Wooden Desks',
    type: 'School furniture',
    category: ProductCategory.equipment,
    priceFrw: 0,
    kind: ListingKind.donate,
    description:
        'Wooden desks with a few marks but plenty of life left. Free for '
        'organisations that can use them.',
  ),
];
