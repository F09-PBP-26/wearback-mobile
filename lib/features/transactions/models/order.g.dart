// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'order.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Order _$OrderFromJson(Map<String, dynamic> json) => Order(
  pk: (json['id'] as num).toInt(),
  orderNumber: json['order_number'] as String?,
  createdAt: DateTime.parse(json['created_at'] as String),
  status: $enumDecode(
    _$OrderStatusEnumMap,
    json['status'],
    unknownValue: OrderStatus.ongoing,
  ),
  itemName: json['item_name'] as String,
  itemSummary: json['item_summary'] as String? ?? '',
  itemCount: (json['item_count'] as num).toInt(),
  sellerName: json['seller_name'] as String?,
  itemImageUrl: json['item_image_url'] as String?,
  price: Order._priceFromJson(json['price']),
  paymentDeadline: json['payment_deadline'] == null
      ? null
      : DateTime.parse(json['payment_deadline'] as String),
  statusMessage: json['status_message'] as String?,
);

Map<String, dynamic> _$OrderToJson(Order instance) => <String, dynamic>{
  'id': instance.pk,
  'order_number': instance.orderNumber,
  'created_at': instance.createdAt.toIso8601String(),
  'status': _$OrderStatusEnumMap[instance.status]!,
  'item_name': instance.itemName,
  'item_summary': instance.itemSummary,
  'item_count': instance.itemCount,
  'seller_name': instance.sellerName,
  'item_image_url': instance.itemImageUrl,
  'price': instance.price,
  'payment_deadline': instance.paymentDeadline?.toIso8601String(),
  'status_message': instance.statusMessage,
};

const _$OrderStatusEnumMap = {
  OrderStatus.ongoing: 'ongoing',
  OrderStatus.paid: 'paid',
  OrderStatus.delivered: 'delivered',
  OrderStatus.completed: 'completed',
  OrderStatus.cancelled: 'cancelled',
};
