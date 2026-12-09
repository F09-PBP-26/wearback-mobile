import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/account/screens/profile_edit_screen.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_browsing_screen.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/carts_service.dart';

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
  final AuthSessionController? authSession;

  const ModuleShell({super.key, this.catalogClient, this.currentUserId, this.authSession});

  @override
  State<ModuleShell> createState() => _ModuleShellState();
}

class _ModuleShellState extends State<ModuleShell> {
  _NavTab _selectedTab = _NavTab.catalog;
  late final AuthSessionController _session;
  late final bool _ownsSession;
  late final ListingApiClient _catalogClient;
  late final bool _ownsCatalogClient;
  late final CartApiClient _cartApiClient;
  late final CartController _cartController;

  @override
  void initState() {
    super.initState();
    _ownsSession = widget.authSession == null;
    _session = widget.authSession ?? AuthSessionController();
    _session.addListener(_onSessionChanged);
    _ownsCatalogClient = widget.catalogClient == null;
    _catalogClient =
        widget.catalogClient ??
        ListingApiClient(listEndpoint: ApiConfig.listingsEndpoint, headersProvider: _session.sessionHeaders);

    _cartApiClient = CartApiClient(headersProvider: _session.sessionHeaders);

    _cartController = CartController(apiClient: _cartApiClient);

    unawaited(_session.restore());
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _cartController.dispose();
    _cartApiClient.close();
    if (_ownsCatalogClient) _catalogClient.close();
    if (_ownsSession) _session.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  void _openReviews() {
    final service = ReviewService(
      listEndpoint: ApiConfig.reviewsEndpoint,
      get: (uri) async {
        try {
          final response = await _session.api.authenticatedGet(uri);
          return ReviewResponse(response.statusCode, utf8.decode(response.bodyBytes));
        } on AuthApiException catch (error) {
          throw ReviewFailure(error.message);
        }
      },
    );
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ReviewListScreen(service: service)));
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

  void _openProfileEdit() {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ProfileEditScreen(session: _session)));
  }

  void _openOrdersAfterCheckout(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);

    if (!mounted) return;

    setState(() {
      _selectedTab = _NavTab.orders;
    });
  }

  Widget _screenFor(_NavTab tab) => switch (tab) {
    _NavTab.catalog => CatalogScreen(
      client: _catalogClient,
      currentUserId: widget.currentUserId ?? _session.user?.id,
      cartController: _cartController,
      authSession: _session,
      onCheckoutSuccess: _openOrdersAfterCheckout,
    ),
    _NavTab.auction => const AuctionBrowsingScreen(),
    _NavTab.orders => TransactionHistoryScreen(authSession: _session),
    _NavTab.account => AccountScreen(
      session: _session,
      onEditProfile: _openProfileEdit,
      onOpenCatalog: () => setState(() => _selectedTab = _NavTab.catalog),
      onOpenAuctions: () => setState(() => _selectedTab = _NavTab.auction),
      onOpenReviews: _openReviews,
      onOpenDropoff: _openDropoff,
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _selectedTab == _NavTab.catalog || _selectedTab == _NavTab.account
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
