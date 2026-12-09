import 'package:flutter/material.dart';
import 'package:wearback_mobile/core/config/image_url.dart';
import 'package:wearback_mobile/features/transactions/models/format.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_footer.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_status.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, this.onAction});

  final Order order;
  final VoidCallback? onAction;

  String? get _actionLabel => switch (order.status) {
    OrderStatus.ongoing =>
      (order.dropoffLocation != null && order.dropoffLocation!.isNotEmpty) ? 'Lihat detail' : 'Atur lokasi drop-off',
    OrderStatus.paid || OrderStatus.delivered => 'Lihat detail',
    OrderStatus.completed => 'Beri ulasan',
    OrderStatus.cancelled => null,
  };

  @override
  Widget build(BuildContext context) {
    final action = _actionLabel;
    return Container(
      decoration: BoxDecoration(
        color: WBColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: WBColors.border),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pesanan #${order.displayNumber}',
                      style: const TextStyle(color: WBColors.primary, fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(formatDateLong(order.createdAt), style: const TextStyle(color: WBColors.muted, fontSize: 14)),
                  ],
                ),
              ),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: WBColors.border),
          ),
          Row(
            children: [
              _Thumb(url: order.itemImageUrl),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: WBColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        '${order.itemCount} item',
                        if (order.sellerName != null && order.sellerName!.isNotEmpty) order.sellerName!,
                      ].join(' · '),
                      style: const TextStyle(color: WBColors.muted, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(order.price),
                      style: const TextStyle(color: WBColors.primary, fontWeight: FontWeight.w800, fontSize: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: OrderFooterText(order: order)),
              if (action != null) ...[
                const SizedBox(width: 12),
                _ActionButton(
                  label: action,
                  filled:
                      order.status == OrderStatus.ongoing ||
                      order.status == OrderStatus.delivered ||
                      order.status == OrderStatus.completed,
                  onTap: onAction ?? () {},
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.checkroom, color: WBColors.muted, size: 36);
    final normalizedUrl = normalizeImageUrl(url ?? '');
    return Container(
      width: 86,
      height: 86,
      decoration: BoxDecoration(color: WBColors.thumbBg, borderRadius: BorderRadius.circular(10)),
      clipBehavior: Clip.antiAlias,
      child: normalizedUrl.isEmpty
          ? fallback
          : Image.network(normalizedUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.filled, required this.onTap});

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? WBColors.primary : WBColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: filled ? WBColors.primary : WBColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              color: filled ? Colors.white : WBColors.primary,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
