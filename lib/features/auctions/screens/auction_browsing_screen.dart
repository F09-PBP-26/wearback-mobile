import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/features/auctions/models/auction.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_detail_screen.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';

class _AuctionPalette {
  static const Color canvas = Color(0xFFEEF2ED);
  static const Color ink = Color(0xFF263D30);
  static const Color muted = Color(0xFF69756B);
  static const Color border = Color(0xFFE1E6DF);
  static const Color searchFill = Color(0xFFE4EAE5);
}

class AuctionBrowsingScreen extends StatefulWidget {
  final AuctionApiClient? client;
  final bool authenticated;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;

  const AuctionBrowsingScreen({
    super.key,
    this.client,
    this.authenticated = false,
    this.onAuthenticate,
    this.onAuthenticationExpired,
  });

  @override
  State<AuctionBrowsingScreen> createState() => _AuctionBrowsingScreenState();
}

class _AuctionBrowsingScreenState extends State<AuctionBrowsingScreen> {
  static const categories = <({String value, String label})>[
    (value: 'tops', label: 'Tops'),
    (value: 'bottoms', label: 'Bottoms'),
    (value: 'outerwear', label: 'Outerwear'),
    (value: 'accessories', label: 'Accessories'),
    (value: 'shoes', label: 'Footwear'),
    (value: 'legwear', label: 'Legwear'),
  ];
  static const orderings = <({String value, String label})>[
    (value: 'ending_soon', label: 'Segera berakhir'),
    (value: 'price_ascending', label: 'Harga terendah'),
    (value: 'price_descending', label: 'Harga tertinggi'),
  ];

  late final AuctionApiClient _client;
  late final bool _ownsClient;
  final TextEditingController _searchController = TextEditingController();
  AuctionPage? _pageData;
  String? _category;
  String _ordering = 'ending_soon';
  String? _error;
  bool _loading = true;
  int _page = 1;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? AuctionApiClient();
    _load(1);
  }

  @override
  void dispose() {
    _request++;
    _searchController.dispose();
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _load(int page) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      _page = page;
    });
    try {
      final result = await _client.fetchAuctions(
        page: page,
        search: _searchController.text,
        category: _category,
        ordering: _ordering,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _pageData = result;
        _loading = false;
      });
    } on AuctionApiException catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Lelang belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _openDetail(AuctionListing auction) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AuctionDetailScreen(
          auctionId: auction.id,
          client: _client,
          authenticated: widget.authenticated,
          onAuthenticate: widget.onAuthenticate,
          onAuthenticationExpired: widget.onAuthenticationExpired,
          onChanged: () => _load(_page),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _buildHeader(),
      Expanded(
        child: ColoredBox(
          color: _AuctionPalette.canvas,
          child: RefreshIndicator(
            color: _AuctionPalette.ink,
            onRefresh: () => _load(_page),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _buildControls(),
                const SizedBox(height: 14),
                _buildCategories(),
                const SizedBox(height: 14),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator(color: _AuctionPalette.ink)),
                  )
                else if (_error != null)
                  _statusCard(_error!, action: 'Coba lagi', onAction: () => _load(_page))
                else if (_pageData != null) ...[
                  if (_pageData!.auctions.isEmpty)
                    _statusCard(
                      _searchController.text.isNotEmpty || _category != null
                          ? 'Tidak ada lelang yang sesuai pencarian atau kategori.'
                          : 'Belum ada pakaian yang dilelang.',
                      icon: Icons.gavel_outlined,
                    )
                  else ...[
                    Text(
                      '${_pageData!.count} lelang',
                      style: const TextStyle(color: _AuctionPalette.muted, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _pageData!.auctions.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 258,
                      ),
                      itemBuilder: (context, index) {
                        final auction = _pageData!.auctions[index];
                        return _AuctionCard(auction: auction, onTap: () => _openDetail(auction));
                      },
                    ),
                  ],
                  if (_pageData!.hasNext || _pageData!.hasPrevious) ...[const SizedBox(height: 16), _pagination()],
                ],
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _buildHeader() => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFE5EBE6))),
    ),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    child: Column(
      children: [
        Row(
          children: [
            SvgPicture.asset('assets/img/brand.svg', height: 28, semanticsLabel: 'WearBack'),
            const Spacer(),
            IconButton(
              tooltip: 'Muat ulang lelang',
              onPressed: _loading ? null : () => _load(_page),
              icon: const Icon(Icons.refresh, color: _AuctionPalette.ink, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 38,
          decoration: BoxDecoration(
            color: _AuctionPalette.searchFill,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFBFC7C1)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _load(1),
                  decoration: const InputDecoration(
                    hintText: 'Cari lelang aktif',
                    hintStyle: TextStyle(color: _AuctionPalette.muted, fontSize: 13),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.only(left: 14, top: 10, bottom: 10),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cari',
                onPressed: () => _load(1),
                icon: const Icon(Icons.search, color: _AuctionPalette.ink, size: 20),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildControls() => Wrap(
    spacing: 10,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _AuctionPalette.border),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _ordering,
            isDense: true,
            style: const TextStyle(color: _AuctionPalette.ink, fontSize: 11, fontWeight: FontWeight.w600),
            items: [for (final option in orderings) DropdownMenuItem(value: option.value, child: Text(option.label))],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _ordering = value);
              _load(1);
            },
          ),
        ),
      ),
      if (_category != null)
        TextButton(
          onPressed: () {
            setState(() => _category = null);
            _load(1);
          },
          child: const Text('Hapus filter'),
        ),
    ],
  );

  Widget _buildCategories() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _CategoryChip(label: 'Semua lot', selected: _category == null, onTap: () => _selectCategory(null)),
      for (final category in categories)
        _CategoryChip(
          label: category.label,
          selected: _category == category.value,
          onTap: () => _selectCategory(category.value),
        ),
    ],
  );

  void _selectCategory(String? category) {
    if (_category == category) return;
    setState(() => _category = category);
    _load(1);
  }

  Widget _statusCard(String message, {IconData icon = Icons.search_off, String? action, VoidCallback? onAction}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _AuctionPalette.border),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: _AuctionPalette.muted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _AuctionPalette.ink),
            ),
            if (action != null && onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(action)),
            ],
          ],
        ),
      );

  Widget _pagination() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Halaman sebelumnya',
        onPressed: _pageData!.hasPrevious ? () => _load(_page - 1) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      Text('Halaman $_page', style: const TextStyle(color: _AuctionPalette.ink, fontSize: 12)),
      IconButton(
        tooltip: 'Halaman berikutnya',
        onPressed: _pageData!.hasNext ? () => _load(_page + 1) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class _AuctionCard extends StatelessWidget {
  final AuctionListing auction;
  final VoidCallback onTap;

  const _AuctionCard({required this.auction, required this.onTap});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: _AuctionPalette.border),
      boxShadow: const [BoxShadow(color: Color(0x0F263B2E), blurRadius: 10, offset: Offset(0, 3))],
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 112,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _AuctionImage(imageUrl: auction.imageUrl),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: _OverlayLabel(text: 'LOT ${auction.id.toString().padLeft(2, '0')}'),
                      ),
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: _OverlayLabel(
                          text: auction.auctionEndAt == null
                              ? auction.hasPendingBid
                                    ? 'Menunggu persetujuan'
                                    : 'Belum dimulai'
                              : null,
                          endAt: auction.auctionEndAt,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                auction.category.trim().isEmpty ? 'PAKAIAN' : auction.category.replaceAll('_', ' ').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _AuctionPalette.muted, fontSize: 9, letterSpacing: 0.7),
              ),
              const SizedBox(height: 3),
              Text(
                auction.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _AuctionPalette.ink, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                auction.totalBids == 0 ? 'Harga listing' : 'Tawaran tertinggi',
                style: const TextStyle(color: _AuctionPalette.muted, fontSize: 9),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      auction.totalBids == 0 ? auction.startingPriceDisplay : auction.currentPriceDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _AuctionPalette.ink, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${auction.totalBids} tawaran',
                    style: const TextStyle(color: _AuctionPalette.muted, fontSize: 9),
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 30,
                child: FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: _AuctionPalette.ink,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                    textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Ajukan tawaran'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _OverlayLabel extends StatelessWidget {
  final String? text;
  final DateTime? endAt;

  const _OverlayLabel({this.text, this.endAt});

  @override
  Widget build(BuildContext context) {
    final label = endAt == null ? Text(text ?? '') : _AuctionCountdown(endAt: endAt!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(5)),
      child: DefaultTextStyle(
        style: const TextStyle(color: _AuctionPalette.ink, fontSize: 9, fontWeight: FontWeight.w600),
        child: label,
      ),
    );
  }
}

class _AuctionCountdown extends StatefulWidget {
  final DateTime endAt;

  const _AuctionCountdown({required this.endAt});

  @override
  State<_AuctionCountdown> createState() => _AuctionCountdownState();
}

class _AuctionCountdownState extends State<_AuctionCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.endAt.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _update());
  }

  @override
  void didUpdateWidget(covariant _AuctionCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endAt != widget.endAt) _remaining = widget.endAt.difference(DateTime.now());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    setState(() => _remaining = widget.endAt.difference(DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final seconds = _remaining.inSeconds;
    if (seconds <= 0) return const Text('Berakhir');
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    final time = hours > 0
        ? '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}'
        : '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
    return Text('Berakhir $time');
  }
}

class _AuctionImage extends StatelessWidget {
  final String imageUrl;

  const _AuctionImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return _placeholder();
    return Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => _placeholder());
  }

  Widget _placeholder() => ColoredBox(
    color: const Color(0xFFF5F5F1),
    child: Image.asset(
      'assets/img/item-photo-placeholder.png',
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const Center(child: Icon(Icons.checkroom_outlined, size: 36)),
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? _AuctionPalette.ink : Colors.white,
    shape: StadiumBorder(side: BorderSide(color: selected ? _AuctionPalette.ink : _AuctionPalette.border)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : _AuctionPalette.ink,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );
}
