import 'package:json_annotation/json_annotation.dart';

part 'order.g.dart';

enum OrderStatus { ongoing, paid, delivered, completed, cancelled }

@JsonSerializable(fieldRename: FieldRename.snake)
class Order {
  const Order({
    required this.pk,
    this.orderNumber,
    required this.createdAt,
    required this.status,
    required this.itemName,
    this.itemSummary = '',
    required this.itemCount,
    this.sellerName,
    this.itemImageUrl,
    required this.price,
    this.paymentDeadline,
    this.statusMessage,
    this.dropoffLocation,
  });

  factory Order.fromJson(Map<String, dynamic> json) => _$OrderFromJson(json);

  @JsonKey(name: 'id')
  final int pk;

  final String? orderNumber;
  final DateTime createdAt;

  @JsonKey(unknownEnumValue: OrderStatus.ongoing)
  final OrderStatus status;

  final String itemName;

  @JsonKey(defaultValue: '')
  final String itemSummary;

  final int itemCount;
  final String? sellerName;
  final String? itemImageUrl;

  @JsonKey(fromJson: _priceFromJson)
  final int price;

  final DateTime? paymentDeadline;
  final String? statusMessage;

  // Belum tersedia di TransactionHistorySerializer.
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? dropoffLocation;

  Map<String, dynamic> toJson() => _$OrderToJson(this);

  /// Mengubah Decimal dari Django menjadi int.
  static int _priceFromJson(dynamic value) {
    if (value == null) return 0;
    return double.parse(value.toString()).round();
  }

  /// {{ transaction.order_number|default:transaction.pk }}
  String get displayNumber => (orderNumber == null || orderNumber!.isEmpty) ? '$pk' : orderNumber!;

  String get displayTitle => itemCount > 1 ? '$itemName + ${itemCount - 1} other item' : itemName;

  bool get paymentExpired => status == OrderStatus.cancelled && statusMessage == 'Payment time expired';
}
