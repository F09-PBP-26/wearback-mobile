import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

/// Header (logo, cart, search)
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
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.autorenew_sharp, color: WBColors.secondary, size: 28),
              const SizedBox(width: 8),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontFamily: GoogleFonts.instrumentSerif().fontFamily,
                    fontSize: 48,
                    height: 1.1,
                  ),
                  children: const [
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
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: onCart,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: WBColors.field,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: WBColors.fieldBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.shopping_cart_outlined, size: 20, color: WBColors.primary),
                      SizedBox(width: 8),
                      Text(
                        'Cart',
                        style: TextStyle(color: WBColors.primary, fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: onQueryChanged,
            style: const TextStyle(fontSize: 16, color: WBColors.primary),
            decoration: InputDecoration(
              hintText: 'Search orders or items',
              hintStyle: const TextStyle(color: WBColors.muted, fontSize: 16),
              filled: true,
              fillColor: WBColors.field,
              contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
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
