import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

class CartRemoveDialog extends StatelessWidget {
  const CartRemoveDialog({super.key, required this.itemName});

  final String itemName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Hapus produk?',
        style: TextStyle(fontFamily: 'serif', fontSize: 24, color: WBColors.primary),
      ),
      content: Text('"$itemName" akan dihapus dari keranjang kamu.', style: const TextStyle(color: WBColors.muted)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal', style: TextStyle(color: WBColors.muted)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
          child: const Text('Hapus'),
        ),
      ],
    );
  }
}
