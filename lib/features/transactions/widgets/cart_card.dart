import 'package:flutter/material.dart';
import 'package:wearback_mobile/core/config/image_url.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/models/format.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_quantity.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_select.dart';

final BoxDecoration wbCardDecoration = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: WBColors.border, width: 0.8),
  boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 8, offset: Offset(0, 2))],
);

class CartItemCard extends StatelessWidget {
  const CartItemCard({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onRemove,
    required this.onIncrease,
    required this.onDecrease,
  });

  final CartItem item;
  final VoidCallback? onToggle;
  final VoidCallback? onRemove;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;

  @override
  Widget build(BuildContext context) {
    final url = normalizeImageUrl(item.imageUrl ?? '');
    const placeholder = Icon(Icons.image_not_supported_outlined, color: WBColors.muted);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      decoration: wbCardDecoration,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(top: 38, right: 10, left: 2),
              child: WBCheckbox(state: item.selected),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 102,
              height: 102,
              color: WBColors.thumbBg,
              alignment: Alignment.center,
              child: url.isEmpty
                  ? placeholder
                  : Image.network(
                      url,
                      width: 102,
                      height: 102,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 102),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: WBColors.primary),
                        ),
                      ),
                      InkWell(
                        onTap: onRemove,
                        borderRadius: BorderRadius.circular(16),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(Icons.delete_outline, size: 22, color: WBColors.muted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${item.sizeLabel} · ${item.conditionLabel} · ${formatRupiah(item.price)} / item',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.3, color: WBColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatRupiah(item.total),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: WBColors.primary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CartQtyStepper(value: item.quantity, onIncrease: onIncrease, onDecrease: onDecrease),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
