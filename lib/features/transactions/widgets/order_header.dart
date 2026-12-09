import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

/// Header (logo, keranjang, pencarian)
class OrdersHeader extends StatelessWidget {
  const OrdersHeader({super.key, required this.onQueryChanged, this.onCart});

  final ValueChanged<String> onQueryChanged;
  final VoidCallback? onCart;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WBColors.surface,
        border: Border(bottom: BorderSide(color: WBColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.autorenew_sharp, color: WBColors.secondary, size: 24),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: RichText(
                    text: const TextSpan(
                      style: TextStyle(fontFamily: 'serif', fontSize: 34, height: 1.1, fontWeight: FontWeight.w600),
                      children: [
                        TextSpan(
                          text: 'Wear',
                          style: TextStyle(color: WBColors.primary),
                        ),
                        TextSpan(
                          text: 'Back',
                          style: TextStyle(color: WBColors.secondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: onCart,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: WBColors.field,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: WBColors.fieldBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shopping_cart_outlined, size: 18, color: WBColors.primary),
                      SizedBox(width: 6),
                      Text(
                        'Keranjang',
                        style: TextStyle(color: WBColors.primary, fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            onChanged: onQueryChanged,
            style: const TextStyle(fontSize: 16, color: WBColors.primary),
            decoration: InputDecoration(
              hintText: 'Cari pesanan atau produk',
              hintStyle: const TextStyle(color: WBColors.muted, fontSize: 16),
              filled: true,
              fillColor: WBColors.field,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              suffixIcon: const Icon(Icons.search, color: WBColors.primary, size: 22),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: WBColors.fieldBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: WBColors.primary, width: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
