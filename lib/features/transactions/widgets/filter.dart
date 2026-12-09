import 'package:flutter/material.dart';

import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

class FilterOrder extends StatelessWidget {
  const FilterOrder({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: selected ? WBColors.primary : WBColors.surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: selected ? WBColors.primary : WBColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : WBColors.primary,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
