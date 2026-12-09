import 'package:flutter/material.dart';
import 'package:wearback_mobile/core/config/image_url.dart';

String formatListingPrice(String? price) {
  if (price == null) return 'Harga belum tersedia';
  final parts = price.split('.');
  final digits = parts.first;
  final groups = <String>[];
  for (var end = digits.length; end > 0; end -= 3) {
    final start = end >= 3 ? end - 3 : 0;
    groups.insert(0, digits.substring(start, end));
  }
  final decimal = parts.length > 1 && parts[1] != '00' ? ',${parts[1]}' : '';
  return 'Rp${groups.join('.')}$decimal';
}

String formatListingLabel(String value, {String fallback = 'Tidak diketahui'}) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return fallback;
  return trimmed
      .replaceAll('_', ' ')
      .split(' ')
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}

String normalizeListingImageUrl(String rawUrl) => normalizeImageUrl(rawUrl);

class ListingImage extends StatelessWidget {
  final String imageUrl;
  final double iconSize;

  const ListingImage({super.key, required this.imageUrl, this.iconSize = 36});

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = normalizeListingImageUrl(imageUrl);
    if (normalizedUrl.isEmpty) return _placeholder();
    return Image.network(normalizedUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => _placeholder());
  }

  Widget _placeholder() => ColoredBox(
    color: const Color(0xFFF5F5F1),
    child: Image.asset(
      'assets/img/item-photo-placeholder.png',
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Center(child: Icon(Icons.checkroom_outlined, size: iconSize)),
    ),
  );
}
