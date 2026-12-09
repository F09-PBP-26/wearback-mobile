import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/format.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_card.dart';

class CartOrderSummary extends StatelessWidget {
  const CartOrderSummary({super.key, required this.selectedQuantity, required this.subtotal, required this.total});

  final int selectedQuantity;
  final int subtotal;
  final int total;

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 17, color: WBColors.muted)),
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: WBColors.primary),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
      decoration: wbCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan pesanan',
            style: TextStyle(fontFamily: 'serif', fontSize: 30, color: WBColors.primary),
          ),
          const SizedBox(height: 8),
          _row('Produk dipilih', '$selectedQuantity item'),
          _row('Subtotal', formatRupiah(subtotal)),
          _row('Pengiriman', 'Saat checkout'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: WBColors.border),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: WBColors.primary),
              ),
              Text(
                formatRupiah(total),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: WBColors.primary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
