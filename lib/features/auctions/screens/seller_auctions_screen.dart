import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/auctions/models/auction.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';

class SellerAuctionsScreen extends StatefulWidget {
  final AuctionApiClient? client;
  final bool authenticated;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;

  const SellerAuctionsScreen({
    super.key,
    this.client,
    this.authenticated = false,
    this.onAuthenticate,
    this.onAuthenticationExpired,
  });

  @override
  State<SellerAuctionsScreen> createState() => _SellerAuctionsScreenState();
}

class _SellerAuctionsScreenState extends State<SellerAuctionsScreen> {
  late final AuctionApiClient _client;
  late final bool _ownsClient;
  late bool _authenticated;
  List<AuctionBid> _myBids = const [];
  List<AuctionListing> _sellerListings = const [];
  String? _error;
  bool _loading = false;
  int? _processingBidId;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? AuctionApiClient();
    _authenticated = widget.authenticated;
    if (_authenticated) _load();
  }

  @override
  void didUpdateWidget(covariant SellerAuctionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authenticated != widget.authenticated) {
      _authenticated = widget.authenticated;
      if (_authenticated) {
        _load();
      } else {
        setState(() {
          _myBids = const [];
          _sellerListings = const [];
          _loading = false;
          _error = null;
          _processingBidId = null;
        });
      }
    }
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _ensureAuthenticated() async {
    if (_authenticated) return;
    final authenticate = widget.onAuthenticate;
    if (authenticate == null) return;
    final signedIn = await authenticate();
    if (!mounted || !signedIn) return;
    setState(() => _authenticated = true);
    await _load();
  }

  Future<void> _load() async {
    if (!_authenticated) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_client.fetchMyBidRecords(), _client.fetchAllSellerAuctions()]);
      if (!mounted) return;
      setState(() {
        _myBids = results[0] as List<AuctionBid>;
        _sellerListings = results[1] as List<AuctionListing>;
        _loading = false;
        _processingBidId = null;
      });
    } on AuctionApiException catch (error) {
      if (!mounted) return;
      if (error.isAuthError) {
        await widget.onAuthenticationExpired?.call();
        if (!mounted) return;
        setState(() {
          _authenticated = false;
          _loading = false;
          _error = null;
        });
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Aktivitas lelang belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _decide(AuctionListing auction, AuctionBid bid, {required bool approve}) async {
    if (_processingBidId != null) return;
    setState(() => _processingBidId = bid.id);
    try {
      final result = await _client.decideOffer(auction.id, bid.id, approve: approve);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      await _load();
    } on AuctionApiException catch (error) {
      if (!mounted) return;
      setState(() => _processingBidId = null);
      if (error.isAuthError) {
        await widget.onAuthenticationExpired?.call();
        if (!mounted) return;
        setState(() => _authenticated = false);
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _processingBidId = null);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Keputusan tawaran belum dapat disimpan. Coba lagi.')));
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      backgroundColor: const Color(0xFFEEF2ED),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF263D30),
        title: const Text('Lelang saya'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang aktivitas',
            onPressed: _loading || !_authenticated ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: _authenticated
            ? const TabBar(
                labelColor: Color(0xFF263D30),
                unselectedLabelColor: Color(0xFF69756B),
                indicatorColor: Color(0xFF263D30),
                tabs: [
                  Tab(text: 'Tawaran saya'),
                  Tab(text: 'Perlu disetujui'),
                ],
              )
            : null,
      ),
      body: !_authenticated
          ? _guestView()
          : _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF263D30)))
          : _error != null
          ? _errorView()
          : TabBarView(children: [_myBidsView(), _pendingOffersView()]),
    ),
  );

  Widget _guestView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.person_outline, size: 40, color: Color(0xFF69756B)),
          const SizedBox(height: 12),
          const Text(
            'Masuk untuk melihat tawaran dan mengelola penawaran pada barangmu.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF263D30)),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _ensureAuthenticated, child: const Text('Masuk')),
        ],
      ),
    ),
  );

  Widget _errorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF69756B)),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );

  Widget _myBidsView() {
    if (_myBids.isEmpty) return _emptyState('Kamu belum mengajukan tawaran.');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _myBids.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final bid = _myBids[index];
          return _activityCard(
            title: bid.listingName,
            subtitle: '${bid.amountDisplay} · ${_formatTime(bid.createdAt)}',
            status: bid.statusDisplay,
            icon: Icons.gavel_outlined,
          );
        },
      ),
    );
  }

  Widget _pendingOffersView() {
    final pending = <({AuctionListing auction, AuctionBid bid})>[
      for (final auction in _sellerListings)
        for (final bid in auction.bids)
          if (bid.status == 'pending') (auction: auction, bid: bid),
    ];
    if (pending.isEmpty) return _emptyState('Tidak ada tawaran yang menunggu persetujuan.');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: pending.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final offer = pending[index];
          final busy = _processingBidId == offer.bid.id;
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offer.auction.name,
                  style: const TextStyle(color: Color(0xFF263D30), fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  '${offer.bid.bidderName} menawarkan ${offer.bid.amountDisplay}',
                  style: const TextStyle(color: Color(0xFF536057), fontSize: 13),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Menyetujui tawaran pertama akan memulai lelang selama 24 jam.',
                  style: TextStyle(color: Color(0xFF69756B), fontSize: 11),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => _decide(offer.auction, offer.bid, approve: false),
                        child: const Text('Tolak'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: busy ? null : () => _decide(offer.auction, offer.bid, approve: true),
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF263D30)),
                        child: busy
                            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Setujui & mulai'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _activityCard({
    required String title,
    required String subtitle,
    required String status,
    required IconData icon,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _cardDecoration(),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xFFEAF0E8),
          child: Icon(icon, color: const Color(0xFF263D30), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Color(0xFF263D30), fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: Color(0xFF69756B), fontSize: 11)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            status,
            textAlign: TextAlign.end,
            style: const TextStyle(color: Color(0xFF536057), fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _emptyState(String message) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 100),
        const Icon(Icons.gavel_outlined, size: 38, color: Color(0xFF69756B)),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF69756B)),
        ),
      ],
    ),
  );

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: const Color(0xFFE1E6DF)),
  );

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }
}
