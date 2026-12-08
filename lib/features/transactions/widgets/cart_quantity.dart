import 'package:flutter/material.dart';

import '../models/wb_colors.dart';

class CartQtyStepper extends StatelessWidget {
  const CartQtyStepper({
    super.key,
    required this.value,
    required this.onIncrease,
    required this.onDecrease,
  });

  final int value;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;

  Widget _btn(IconData icon, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 32,
          height: 38,
          child: Icon(
            icon,
            size: 16,
            color: onTap == null ? WBColors.fieldBorder : WBColors.primary,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WBColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.remove, onDecrease),
          SizedBox(
            width: 22,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: WBColors.primary,
              ),
            ),
          ),
          _btn(Icons.add, onIncrease),
        ],
      ),
    );
  }
}
