int _parsePrice(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    final parsed = double.tryParse(value.trim());
    if (parsed != null) return parsed.round();
  }
  throw FormatException('Harga produk tidak valid: $value');
}

class CartItem {
  const CartItem({
    required this.id,
    required this.listingId,
    required this.listingName,
    required this.listingPrice,
    this.listingImage,
    required this.listingStock,
    required this.quantity,
    this.selected = false,
    this.size,
    this.condition,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: (json['id'] as num).toInt(),
      listingId: (json['listing_id'] as num).toInt(),
      listingName: json['listing_name'] as String,
      listingPrice: _parsePrice(json['listing_price']),
      listingImage: json['listing_image'] as String?,
      listingStock: (json['listing_stock'] as num).toInt(),
      quantity: (json['quantity'] as num).toInt(),
      selected: json['selected'] as bool? ?? false,
      size: json['size'] as String?,
      condition: json['condition'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'listing_id': listingId,
    'listing_name': listingName,
    'listing_price': listingPrice,
    'listing_image': listingImage,
    'listing_stock': listingStock,
    'quantity': quantity,
    'selected': selected,
    'size': size,
    'condition': condition,
  };

  final int id;
  final int listingId;
  final String listingName;
  final int listingPrice;
  final String? listingImage;
  final int listingStock;
  final int quantity;
  final bool selected;
  final String? size;
  final String? condition;

  String get name => listingName;
  String? get imageUrl => listingImage;
  int get price => listingPrice;
  int get stock => listingStock;

  int get total => price * quantity;

  String get sizeLabel => (size == null || size!.trim().isEmpty) ? 'Tidak disebutkan' : size!.trim();

  String get conditionLabel =>
      (condition == null || condition!.trim().isEmpty) ? 'Tidak disebutkan' : condition!.trim();

  bool get canIncrease => stock > 0 && quantity < stock;
  bool get canDecrease => quantity > 1;

  CartItem copyWith({int? quantity, bool? selected}) {
    return CartItem(
      id: id,
      listingId: listingId,
      listingName: listingName,
      listingPrice: listingPrice,
      listingImage: listingImage,
      listingStock: listingStock,
      quantity: quantity ?? this.quantity,
      selected: selected ?? this.selected,
      size: size,
      condition: condition,
    );
  }
}
