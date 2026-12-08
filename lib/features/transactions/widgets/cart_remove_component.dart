import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/wb_colors.dart';

class CartRemoveDialog extends StatelessWidget {
  const CartRemoveDialog({super.key, required this.itemName});
  final String itemName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('Remove item?',
              style: GoogleFonts.instrumentSerif(
                fontSize: 24,
                color: WBColors.primary,
              ),
            ),
      content: Text('"$itemName" will be removed from your cart.',
          style: const TextStyle(color: WBColors.muted)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child:
              const Text('Cancel', style: TextStyle(color: WBColors.muted)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
          child: const Text('Remove'),
        ),
      ],
    );
  }
}
