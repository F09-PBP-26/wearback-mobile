import 'package:flutter/material.dart';
import 'package:wearback_mobile/core/widgets/module_placeholder.dart';

class AccountScreen extends StatelessWidget {
  final VoidCallback? onOpenReviews;
  final VoidCallback? onOpenDropoff;

  const AccountScreen({super.key, this.onOpenReviews, this.onOpenDropoff});

  @override
  Widget build(BuildContext context) {
    final hasShortcuts = onOpenReviews != null || onOpenDropoff != null;
    if (!hasShortcuts) {
      return const ModulePlaceholder('Login dan pengaturan profil sedang disiapkan.');
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: ModulePlaceholder('Login dan pengaturan profil sedang disiapkan.'),
        ),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE5EBE6)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (onOpenReviews != null)
                ListTile(
                  leading: const Icon(Icons.rate_review_outlined, color: Color(0xFF263D30)),
                  title: const Text('Ulasan & Rating Penjual'),
                  trailing: const Icon(Icons.chevron_right, color: Color(0xFF69756B)),
                  onTap: onOpenReviews,
                ),
              if (onOpenReviews != null && onOpenDropoff != null)
                const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFE5EBE6)),
              if (onOpenDropoff != null)
                ListTile(
                  leading: const Icon(Icons.location_on_outlined, color: Color(0xFF263D30)),
                  title: const Text('Lokasi Drop-off & Pengiriman'),
                  trailing: const Icon(Icons.chevron_right, color: Color(0xFF69756B)),
                  onTap: onOpenDropoff,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
