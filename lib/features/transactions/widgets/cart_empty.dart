import 'package:flutter/material.dart';

import '../models/wb_colors.dart';

class CartEmpty extends StatelessWidget {
  const CartEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shopping_bag_outlined, size: 56, color: WBColors.muted),
          SizedBox(height: 12),
          Text('Your cart is empty',
              style: TextStyle(fontSize: 18, color: WBColors.primary)),
        ],
      ),
    );
  }
}
