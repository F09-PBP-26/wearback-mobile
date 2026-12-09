import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/account/screens/login_register_screen.dart';
import 'package:wearback_mobile/features/account/screens/profile_edit_screen.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_browsing_screen.dart';
import 'package:wearback_mobile/features/auctions/screens/seller_auctions_screen.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';
import 'package:wearback_mobile/features/transactions/screens/cart_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';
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
  late final AuctionApiClient _auctionClient;
  late final TransactionService _transactionService;
  late final CartApiClient _cartClient;
  late final CartController _cartController;
  int? _lastUserId;
  int _ordersRefreshVersion = 0;

  @override
  void initState() {
    super.initState();
    _ownsSession = widget.authSession == null;
    _session = widget.authSession ?? AuthSessionController();
    _lastUserId = _session.user?.id;
    _session.addListener(_onSessionChanged);
    _ownsCatalogClient = widget.catalogClient == null;
    _catalogClient =
        widget.catalogClient ??
        ListingApiClient(listEndpoint: ApiConfig.listingsEndpoint, headersProvider: _session.sessionHeaders);
    _auctionClient = AuctionApiClient(endpoint: ApiConfig.auctionsEndpoint, headersProvider: _session.sessionHeaders);
    _transactionService = TransactionService(
      endpoint: ApiConfig.transactionsHistoryEndpoint,
      headersProvider: _session.sessionHeaders,
    );
    _cartClient = CartApiClient(endpoint: ApiConfig.cartEndpoint, headersProvider: _session.sessionHeaders);
    _cartController = CartController(apiClient: _cartClient);
    unawaited(_session.restore());
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    if (_ownsCatalogClient) _catalogClient.close();
    _auctionClient.close();
    _transactionService.close();
    _cartController.dispose();
    _cartClient.close();
    if (_ownsSession) _session.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    final currentUserId = _session.user?.id;
    if (currentUserId != _lastUserId) {
      _lastUserId = currentUserId;
      _cartController.clear();
    }
    if (mounted) setState(() {});
  }

  void _openReviews() {
    final service = ReviewService(
      listEndpoint: ApiConfig.reviewsEndpoint,
      actionsEndpoint: ApiConfig.reviewActionsEndpoint,
      ordersEndpoint: ApiConfig.reviewOrdersEndpoint,
      post: (uri, fields) async {
        try {
          final response = await _session.api.authenticatedPostForm(uri, fields);
          if (response.statusCode == 401 ||
              response.statusCode == 403 ||
              (response.statusCode >= 300 && response.statusCode < 400)) {
            await _expireSession();
          }
          return ReviewResponse(response.statusCode, utf8.decode(response.bodyBytes));
        } on AuthApiException catch (error) {
          throw ReviewFailure(error.message);
        }
      },
      get: (uri) async {
        try {
          final response = await _session.api.authenticatedGet(uri);
          if (response.statusCode == 401 ||
              response.statusCode == 403 ||
              (response.statusCode >= 300 && response.statusCode < 400)) {
            await _expireSession();
          }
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

  Future<bool> _openLogin() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => LoginRegisterScreen(session: _session)),
    );
    return result == true;
  }

  Future<void> _expireSession() => _session.expireSession();

  void _openOrdersAfterCheckout(BuildContext checkoutContext) {
    Navigator.of(checkoutContext).popUntil((route) => route.isFirst);
    if (!mounted) return;
    setState(() {
      _selectedTab = _NavTab.orders;
      _ordersRefreshVersion++;
    });
  }

  Future<void> _openCart() async {
    if (_session.user == null) {
      final loggedIn = await _openLogin();
      if (!loggedIn || _session.user == null || !mounted) return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CartScreen(
          controller: _cartController,
          onCheckoutSuccess: _openOrdersAfterCheckout,
          onAuthenticate: _openLogin,
          onAuthenticationExpired: _expireSession,
        ),
      ),
    );
  }

  void _openSellerAuctions() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SellerAuctionsScreen(
          client: _auctionClient,
          authenticated: _session.user != null,
          onAuthenticate: _openLogin,
          onAuthenticationExpired: _expireSession,
        ),
      ),
    );
  }

  Widget _screenFor(_NavTab tab) => switch (tab) {
    _NavTab.catalog => CatalogScreen(
      client: _catalogClient,
      currentUserId: widget.currentUserId ?? _session.user?.id,
      currentUserIdProvider: () => widget.currentUserId ?? _session.user?.id,
      defaultLocation: _session.user?.location,
      defaultContactEmail: _session.user?.email,
      onAuthenticate: _openLogin,
      onAuthenticationExpired: _expireSession,
      onOpenCart: _openCart,
      onAddToCart: (listingId, quantity) async {
        try {
          await _cartController.add(listingId, quantity: quantity);
        } on TransactionApiException catch (error) {
          if (error.isAuthError) {
            await _expireSession();
            _cartController.clear();
          }
          rethrow;
        }
      },
    ),
    _NavTab.auction => AuctionBrowsingScreen(
      client: _auctionClient,
      authenticated: _session.user != null,
      onAuthenticate: _openLogin,
      onAuthenticationExpired: _expireSession,
    ),
    _NavTab.orders => TransactionHistoryScreen(
      service: _transactionService,
      cartClient: _cartClient,
      authenticated: _session.user != null,
      refreshVersion: _ordersRefreshVersion,
      onAuthenticate: _openLogin,
      onAuthenticationExpired: _expireSession,
      onOpenCart: _openCart,
      onOpenDropoff: _openDropoff,
      onOpenReviews: _openReviews,
    ),
    _NavTab.account => AccountScreen(
      session: _session,
      onEditProfile: _openProfileEdit,
      onOpenCatalog: () => setState(() => _selectedTab = _NavTab.catalog),
      onOpenAuctions: _openSellerAuctions,
      onOpenReviews: _openReviews,
      onOpenDropoff: _openDropoff,
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
          _selectedTab == _NavTab.catalog ||
              _selectedTab == _NavTab.auction ||
              _selectedTab == _NavTab.orders ||
              _selectedTab == _NavTab.account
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
