import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

class OrdersEmptyState extends StatelessWidget {
  const OrdersEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined, size: 48, color: WBColors.muted),
          SizedBox(height: 12),
          Text(
            'Belum ada transaksi',
            style: TextStyle(color: WBColors.primary, fontWeight: FontWeight.w700, fontSize: 16),
          ),
          SizedBox(height: 4),
          Text('Pesanan kamu akan muncul di sini.', style: TextStyle(color: WBColors.muted, fontSize: 14)),
        ],
      ),
    );
  }
}
