// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cart.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CartItem _$CartItemFromJson(Map<String, dynamic> json) => CartItem(
  id: (json['id'] as num).toInt(),
  listingId: (json['listing_id'] as num).toInt(),
  listingName: json['listing_name'] as String,
  listingPrice: _priceFromJson(json['listing_price']),
  listingImage: json['listing_image'] as String?,
  listingStock: (json['listing_stock'] as num).toInt(),
  quantity: (json['quantity'] as num).toInt(),
  selected: json['selected'] as bool? ?? false,
);

Map<String, dynamic> _$CartItemToJson(CartItem instance) => <String, dynamic>{
  'id': instance.id,
  'listing_id': instance.listingId,
  'listing_name': instance.listingName,
  'listing_price': instance.listingPrice,
  'listing_image': instance.listingImage,
  'listing_stock': instance.listingStock,
  'quantity': instance.quantity,
  'selected': instance.selected,
};
