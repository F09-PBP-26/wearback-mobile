import 'package:flutter/material.dart';

import '../models/wb_colors.dart';

class CartTopBar extends StatelessWidget {
  const CartTopBar({super.key, required this.productCount});
  final int productCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: WBColors.border, width: 0.8)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(20),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_back, size: 24, color: WBColors.primary),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Continue shopping',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: WBColors.primary,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: WBColors.ongoingBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$productCount products',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: WBColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
