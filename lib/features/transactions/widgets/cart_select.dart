import 'package:flutter/material.dart';

import '../models/wb_colors.dart';

class WBCheckbox extends StatelessWidget {
  const WBCheckbox({super.key, required this.state});

  /// true = checked, null = indeterminate, false = empty
  final bool? state;

  static const double _size = 26;

  @override
  Widget build(BuildContext context) {
    final filled = state != false;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: filled ? WBColors.primary : Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: filled ? WBColors.primary : WBColors.fieldBorder,
          width: 1.5,
        ),
      ),
      child: state == true
          ? const Icon(Icons.check, size: _size * 0.65, color: Colors.white)
          : state == null
              ? const Icon(Icons.remove, size: _size * 0.7, color: Colors.white)
              : null,
    );
  }
}

class CartSelectAllRow extends StatelessWidget {
  const CartSelectAllRow({
    super.key,
    required this.state,
    required this.selectedCount,
    required this.total,
    required this.onTap,
  });

  /// true = all, null = some, false = none (matches CartController.selectAllState)
  final bool? state;
  final int selectedCount;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Row(
            children: [
              WBCheckbox(state: state),
              const SizedBox(width: 12),
              const Text(
                'Select all',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: WBColors.primary,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Text(
          '$selectedCount of $total selected',
          style: const TextStyle(fontSize: 15, color: WBColors.muted),
        ),
      ],
    );
  }
}
