import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';
import 'package:wearback_mobile/features/listings/widgets/listing_display.dart';

class CatalogItemCard extends StatelessWidget {
  final Listing listing;
  final VoidCallback onTap;

  const CatalogItemCard({super.key, required this.listing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sizeText = listing.size.trim();
    final hasPrice = listing.price != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE1E6DF)),
        boxShadow: const [BoxShadow(color: Color(0x0F263B2E), blurRadius: 12, offset: Offset(0, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 126,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ListingImage(imageUrl: listing.imageUrl),
                        if (!listing.isAvailable)
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xD9263D30),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const Text(
                                'Tidak tersedia',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  height: 12 / 9,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatListingLabel(listing.category).toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF69756B),
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.8,
                            height: 12 / 9,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          listing.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF263D30),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 17 / 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatListingPrice(listing.price),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: hasPrice ? const Color(0xFF263D30) : const Color(0xFF69756B),
                            fontSize: hasPrice ? 14 : 11,
                            fontWeight: FontWeight.w600,
                            height: hasPrice ? 18 / 14 : 15 / 11,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            if (sizeText.isNotEmpty) ...[
                              Flexible(
                                child: _MetaBadge(
                                  text: 'Size: $sizeText',
                                  backgroundColor: const Color(0xFFF5F5F1),
                                  textColor: const Color(0xFF69756B),
                                ),
                              ),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: _MetaBadge(
                                text: formatListingLabel(listing.condition),
                                backgroundColor: const Color(0xFFEAF0E8),
                                textColor: const Color(0xFF263D30),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  final String text;
  final Color backgroundColor;
  final Color textColor;

  const _MetaBadge({required this.text, required this.backgroundColor, required this.textColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: backgroundColor, borderRadius: BorderRadius.circular(5)),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.w400, height: 13 / 10),
      ),
    );
  }
}
