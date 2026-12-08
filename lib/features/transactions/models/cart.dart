
import 'package:json_annotation/json_annotation.dart';

part 'cart.g.dart';

int _priceFromJson(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return double.parse(value).toInt();
  throw FormatException('Invalid listing price: $value');
}

@JsonSerializable(fieldRename: FieldRename.snake)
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

  factory CartItem.fromJson(Map<String, dynamic> json) =>
      _$CartItemFromJson(json);

  Map<String, dynamic> toJson() => _$CartItemToJson(this);

  final int id;
  final int listingId;
  final String listingName;

  @JsonKey(fromJson: _priceFromJson)
  final int listingPrice;

  final String? listingImage;
  final int listingStock;
  final int quantity;
  final bool selected;

  // Tidak dikirim oleh CartItemSerializer saat ini.
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? size;

  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? condition;

  // Shortcut agar CartScreen dan widget lama tetap kompatibel.
  String get name => listingName;
  String? get imageUrl => listingImage;
  int get price => listingPrice;
  int get stock => listingStock;

  int get total => price * quantity;

  String get sizeLabel =>
      (size == null || size!.isEmpty) ? 'Not specified' : size!;

  String get conditionLabel =>
      (condition == null || condition!.isEmpty)
          ? 'Not specified'
          : condition!;

  bool get canIncrease => stock > 0 && quantity < stock;
  bool get canDecrease => quantity > 1;

  CartItem copyWith({
    int? quantity,
    bool? selected,
  }) {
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
