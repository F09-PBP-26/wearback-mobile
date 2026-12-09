import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, String label, Widget? lead, Color fg) = switch (status) {
      OrderStatus.ongoing => (WBColors.ongoingBg, 'Berlangsung', _dot(WBColors.primary), WBColors.primary),
      OrderStatus.paid => (WBColors.paidBg, 'Menunggu penjual', _dot(WBColors.brown), WBColors.primary),
      OrderStatus.delivered => (WBColors.completedBg, 'Dikirim', _check(), WBColors.primary),
      OrderStatus.completed => (WBColors.completedBg, 'Selesai', _check(), WBColors.primary),
      OrderStatus.cancelled => (WBColors.cancelledBg, 'Dibatalkan', null, WBColors.red),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (lead != null) ...[lead, const SizedBox(width: 7)],
          Text(
            label,
            style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ],
      ),
    );
  }

  static Widget _dot(Color c) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );

  static Widget _check() => const Icon(Icons.check, size: 15, color: WBColors.primary);
}
