import 'package:material_ui/material_ui.dart';

/// Furniture categories shown as chips and sections on the home screen.
enum ProductCategory {
  livingRoom('Living Room', Icons.weekend_outlined),
  bedroom('Bedroom', Icons.bed_outlined),
  dining('Dining', Icons.table_restaurant_outlined),
  storage('Storage', Icons.kitchen_outlined);

  const ProductCategory(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// A product for sale. [imageAsset] is null until a photo is available, and a
/// tidy placeholder is shown instead. Videos are found by product id, see
/// `VideoLibrary`.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.type,
    required this.category,
    required this.priceFrw,
    required this.rating,
    required this.reviews,
    required this.description,
    this.tag,
    this.imageAsset,
  });

  final String id;
  final String name;

  /// What it is, for example "Armchairs".
  final String type;
  final ProductCategory category;
  final int priceFrw;
  final double rating;
  final int reviews;
  final String description;

  /// A small label such as "New" or "Popular".
  final String? tag;
  final String? imageAsset;
}

/// The products in the app until listings come from a server.
const List<Product> catalog = [
  Product(
    id: 'lamu-armchair',
    name: 'Lamu Armchair',
    type: 'Armchairs',
    category: ProductCategory.livingRoom,
    priceFrw: 120000,
    rating: 4.8,
    reviews: 32,
    tag: 'Popular',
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
    rating: 4.9,
    reviews: 18,
    tag: 'New',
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
    priceFrw: 85000,
    rating: 4.7,
    reviews: 24,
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
    priceFrw: 340000,
    rating: 4.9,
    reviews: 27,
    tag: 'Popular',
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
    rating: 4.8,
    reviews: 15,
    tag: 'New',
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
    rating: 4.6,
    reviews: 22,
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
    rating: 4.7,
    reviews: 11,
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
    priceFrw: 195000,
    rating: 4.6,
    reviews: 21,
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
    rating: 4.4,
    reviews: 30,
    tag: 'Popular',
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
    rating: 4.5,
    reviews: 9,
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
    rating: 4.5,
    reviews: 12,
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
    rating: 4.6,
    reviews: 19,
    tag: 'New',
    description:
        'An open five-shelf bookcase in oak. Good for books, plants and '
        'storage baskets.',
    imageAsset: 'assets/images/products/ruhondo-bookshelf.jpg',
  ),
];
