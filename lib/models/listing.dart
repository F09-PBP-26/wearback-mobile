class Listing {
  final int id;
  final int sellerId;
  final String sellerName;
  final String name;
  final String description;

  /// Decimal value from DRF, kept as text to avoid floating-point rounding.
  final String? price;
  final String imageUrl;
  final String category;
  final String size;
  final String condition;
  final String brand;
  final String material;
  final String style;
  final String location;
  final int stock;
  final bool isAvailable;

  /// Absent for guests; an empty string means the seller did not publish one.
  final String? contactEmail;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Listing({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.category,
    required this.size,
    required this.condition,
    required this.brand,
    required this.material,
    required this.style,
    required this.location,
    required this.stock,
    required this.isAvailable,
    required this.contactEmail,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Listing.fromJson(Map<String, dynamic> json) => Listing(
    id: json['id'] as int,
    sellerId: json['seller'] as int,
    sellerName: json['seller_name'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    price: json['price']?.toString(),
    imageUrl: json['image_url'] as String,
    category: json['category'] as String,
    size: json['size'] as String,
    condition: json['condition'] as String,
    brand: json['brand'] as String,
    material: json['material'] as String,
    style: json['style'] as String,
    location: json['location'] as String,
    stock: json['stock'] as int,
    isAvailable: json['is_available'] as bool,
    contactEmail: json['contact_email'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
  );
}

class ListingPage {
  final int count;
  final String? next;
  final String? previous;
  final List<Listing> listings;

  const ListingPage({
    required this.count,
    required this.next,
    required this.previous,
    required this.listings,
  });

  bool get hasNext => next != null;
  bool get hasPrevious => previous != null;

  factory ListingPage.fromJson(Map<String, dynamic> json) => ListingPage(
    count: json['count'] as int,
    next: json['next'] as String?,
    previous: json['previous'] as String?,
    listings: (json['results'] as List<dynamic>)
        .map((item) => Listing.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

/// Editable fields accepted by the Django listing serializer.
class ListingInput {
  final String name;
  final String price;
  final String category;
  final String size;
  final String condition;
  final String description;
  final String imageUrl;
  final String brand;
  final String material;
  final String style;
  final String location;
  final int stock;
  final String contactEmail;

  const ListingInput({
    required this.name,
    required this.price,
    required this.category,
    required this.size,
    required this.condition,
    this.description = '',
    this.imageUrl = '',
    this.brand = '',
    this.material = '',
    this.style = '',
    this.location = '',
    this.stock = 1,
    this.contactEmail = '',
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price,
    'category': category,
    'size': size,
    'condition': condition,
    'description': description,
    'image_url': imageUrl,
    'brand': brand,
    'material': material,
    'style': style,
    'location': location,
    'stock': stock,
    'contact_email': contactEmail,
  };
}

class ListingFilter {
  static const List<({String value, String label})> categories = [
    (value: 'tops', label: 'Tops'),
    (value: 'bottoms', label: 'Bottoms'),
    (value: 'outerwear', label: 'Outerwear'),
    (value: 'accessories', label: 'Accessories'),
    (value: 'shoes', label: 'Footwear'),
    (value: 'legwear', label: 'Legwear'),
  ];

  static const List<({String value, String label})> conditions = [
    (value: 'like_new', label: 'Like new'),
    (value: 'great', label: 'Great'),
    (value: 'good', label: 'Good'),
    (value: 'fair', label: 'Fair'),
  ];

  final String search;
  final String? category;
  final String? condition;

  const ListingFilter({
    this.search = '',
    this.category,
    this.condition,
  });

  bool get isActive =>
      search.trim().isNotEmpty ||
      (category != null && category!.isNotEmpty) ||
      (condition != null && condition!.isNotEmpty);

  Map<String, String> toQueryParameters({required int page}) {
    final params = <String, String>{'page': '$page'};
    final trimmedSearch = search.trim();
    if (trimmedSearch.isNotEmpty) params['search'] = trimmedSearch;
    if (category != null && category!.isNotEmpty) {
      params['category'] = category!;
    }
    if (condition != null && condition!.isNotEmpty) {
      params['condition'] = condition!;
    }
    return params;
  }
}
