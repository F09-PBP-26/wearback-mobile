import 'package:flutter/material.dart';

import '../models/format.dart'; 
import '../models/wb_colors.dart';

class CartBuyBar extends StatelessWidget {
  const CartBuyBar({
    super.key,
    required this.total,
    required this.quantity,
    required this.enabled,
    required this.loading,
    required this.onBuy,
  });

  final int total;
  final int quantity;
  final bool enabled;
  final bool loading;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: WBColors.border, width: 0.8)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        14 + MediaQuery.of(context).padding.bottom,
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total',
                  style: TextStyle(fontSize: 14, color: WBColors.muted)),
              const SizedBox(height: 2),
              Text(
                formatRupiah(total),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: WBColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(width: 28),
          Expanded(
            child: SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: enabled ? onBuy : null,
                style: FilledButton.styleFrom(
                  backgroundColor: WBColors.primary,
                  disabledBackgroundColor:
                      WBColors.primary.withValues(alpha: 0.35),
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600),
                ),
                child: loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text('Buy ($quantity items)'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
