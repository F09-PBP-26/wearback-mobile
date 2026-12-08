import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_browsing_screen.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';

class _BottomNavPalette {
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE5EBE6);
  static const Color activePill = Color(0xFFEAF0E8);
  static const Color activeInk = Color(0xFF263D30);
  static const Color inactiveInk = Color(0xFF69756B);
}

enum _NavTab {
  catalog('Katalog', 'Katalog & Listing Pakaian', 'assets/img/nav-catalog.svg'),
  auction('Lelang', 'Lelang', 'assets/img/nav-auction.svg'),
  orders('Pesanan', 'Transaksi & Riwayat', 'assets/img/nav-orders.svg'),
  account('Akun', 'Akun & Profil', 'assets/img/nav-account.svg');

  const _NavTab(this.label, this.title, this.iconAsset);

  final String label;
  final String title;
  final String iconAsset;
}

class ModuleShell extends StatefulWidget {
  final ListingApiClient? catalogClient;
  final int? currentUserId;

  const ModuleShell({super.key, this.catalogClient, this.currentUserId});

  @override
  State<ModuleShell> createState() => _ModuleShellState();
}

class _ModuleShellState extends State<ModuleShell> {
  _NavTab _selectedTab = _NavTab.catalog;

  void _openReviews() {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ReviewListScreen()));
  }

  void _openDropoff() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Lokasi Drop-off & Pengiriman')),
          body: const DropoffScreen(),
        ),
      ),
    );
  }

  Widget _screenFor(_NavTab tab) => switch (tab) {
    _NavTab.catalog => CatalogScreen(client: widget.catalogClient, currentUserId: widget.currentUserId),
    _NavTab.auction => const AuctionBrowsingScreen(),
    _NavTab.orders => const TransactionHistoryScreen(),
    _NavTab.account => AccountScreen(onOpenReviews: _openReviews, onOpenDropoff: _openDropoff),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _selectedTab == _NavTab.catalog
          ? null
          : AppBar(title: Text(_selectedTab.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: SafeArea(bottom: false, child: _screenFor(_selectedTab)),
      bottomNavigationBar: _WearBackBottomNav(
        selectedTab: _selectedTab,
        onSelect: (tab) {
          if (tab == _selectedTab) return;
          setState(() => _selectedTab = tab);
        },
      ),
    );
  }
}

class _WearBackBottomNav extends StatelessWidget {
  final _NavTab selectedTab;
  final ValueChanged<_NavTab> onSelect;

  const _WearBackBottomNav({required this.selectedTab, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _BottomNavPalette.surface,
        border: Border(top: BorderSide(color: _BottomNavPalette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final tab in _NavTab.values)
                _BottomNavItem(tab: tab, selected: tab == selectedTab, onTap: () => onSelect(tab)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final _NavTab tab;
  final bool selected;
  final VoidCallback onTap;

  const _BottomNavItem({required this.tab, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? _BottomNavPalette.activeInk : _BottomNavPalette.inactiveInk;

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? _BottomNavPalette.activePill : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: SvgPicture.asset(
                  tab.iconAsset,
                  width: 20,
                  height: 20,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
