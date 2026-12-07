import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';

enum _Module {
  accountAndAuction('Autentikasi, Profil & Auction', Icons.person_outline),
  catalog('Katalog & Listing Pakaian', Icons.checkroom_outlined),
  reviews('Ulasan & Rating Penjual', Icons.rate_review_outlined),
  transactions('Transaksi & Riwayat', Icons.receipt_long),
  dropOff('Lokasi Drop-off & Pengiriman', Icons.location_on_outlined);

  const _Module(this.title, this.icon);

  final String title;
  final IconData icon;
}

class ModuleShell extends StatefulWidget {
  final ListingApiClient? catalogClient;
  final int? currentUserId;

  const ModuleShell({super.key, this.catalogClient, this.currentUserId});

  @override
  State<ModuleShell> createState() => _ModuleShellState();
}

class _ModuleShellState extends State<ModuleShell> {
  _Module _selectedModule = _Module.catalog;

  Widget _screenFor(_Module module) => switch (module) {
    _Module.accountAndAuction => const AccountScreen(),
    _Module.catalog => CatalogScreen(client: widget.catalogClient, currentUserId: widget.currentUserId),
    _Module.reviews => const ReviewListScreen(),
    _Module.transactions => const TransactionHistoryScreen(),
    _Module.dropOff => const DropoffScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_selectedModule.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                child: Text('WearBack', style: theme.textTheme.titleLarge),
              ),
              for (final module in _Module.values)
                ListTile(
                  leading: Icon(module.icon),
                  title: Text(module.title),
                  shape: const StadiumBorder(),
                  selected: module == _selectedModule,
                  selectedColor: theme.colorScheme.onSecondaryContainer,
                  selectedTileColor: theme.colorScheme.secondaryContainer,
                  onTap: () {
                    setState(() => _selectedModule = module);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
      body: SafeArea(child: _screenFor(_selectedModule)),
    );
  }
}
