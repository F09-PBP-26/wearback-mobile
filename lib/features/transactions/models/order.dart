enum OrderStatus { ongoing, paid, delivered, completed, cancelled }

OrderStatus _parseOrderStatus(Object? raw) {
  return switch (raw?.toString().toLowerCase()) {
    'ongoing' => OrderStatus.ongoing,
    'paid' => OrderStatus.paid,
    'delivered' => OrderStatus.delivered,
    'completed' => OrderStatus.completed,
    'cancelled' => OrderStatus.cancelled,
    _ => OrderStatus.ongoing,
  };
}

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

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      pk: (json['id'] as num).toInt(),
      orderNumber: json['order_number']?.toString(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      status: _parseOrderStatus(json['status']),
      itemName: json['item_name'] as String,
      itemSummary: json['item_summary'] as String? ?? '',
      itemCount: (json['item_count'] as num).toInt(),
      sellerName: json['seller_name'] as String?,
      itemImageUrl: json['item_image_url'] as String?,
      price: _priceFromJson(json['price']),
      paymentDeadline: json['payment_deadline'] == null
          ? null
          : DateTime.parse(json['payment_deadline'] as String).toLocal(),
      statusMessage: json['status_message'] as String?,
      dropoffLocation: json['dropoff_location'] as String?,
    );
  }

  final int pk;
  final String? orderNumber;
  final DateTime createdAt;
  final OrderStatus status;
  final String itemName;
  final String itemSummary;
  final int itemCount;
  final String? sellerName;
  final String? itemImageUrl;
  final int price;
  final DateTime? paymentDeadline;
  final String? statusMessage;
  final String? dropoffLocation;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': pk,
    'order_number': orderNumber,
    'created_at': createdAt.toIso8601String(),
    'status': status.name,
    'item_name': itemName,
    'item_summary': itemSummary,
    'item_count': itemCount,
    'seller_name': sellerName,
    'item_image_url': itemImageUrl,
    'price': price,
    'payment_deadline': paymentDeadline?.toIso8601String(),
    'status_message': statusMessage,
  };

  /// Mengubah Decimal dari Django menjadi int.
  static int _priceFromJson(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.round();
    return double.parse(value.toString()).round();
  }

  String get displayNumber => (orderNumber == null || orderNumber!.isEmpty) ? '$pk' : orderNumber!;

  String get displayTitle => itemCount > 1 ? '$itemName + ${itemCount - 1} produk lainnya' : itemName;

  bool get paymentExpired {
    if (status != OrderStatus.cancelled) return false;
    final msg = (statusMessage ?? '').toLowerCase();
    return msg.contains('expired') || msg.contains('kedaluwarsa') || msg.contains('habis');
  }
}
