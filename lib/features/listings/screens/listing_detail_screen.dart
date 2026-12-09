import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';
import 'package:wearback_mobile/features/listings/screens/listing_form_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/listings/widgets/listing_display.dart';

class _DetailPalette {
  static const Color surface = Colors.white;
  static const Color canvas = Color(0xFFF5F5F1);
  static const Color border = Color(0xFFE5EBE6);
  static const Color cardBorder = Color(0xFFE1E6DF);
  static const Color pillFill = Color(0xFFE4EAE5);
  static const Color pillBorder = Color(0xFFBFC7C1);
  static const Color ink = Color(0xFF263D30);
  static const Color muted = Color(0xFF69756B);
}

class ListingDetailScreen extends StatefulWidget {
  final int listingId;
  final ListingApiClient? client;
  final int? currentUserId;
  final int? Function()? currentUserIdProvider;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;
  final VoidCallback? onOpenCart;
  final Future<void> Function(int listingId, int quantity)? onAddToCart;
  final VoidCallback? onChanged;

  const ListingDetailScreen({
    super.key,
    required this.listingId,
    this.client,
    this.currentUserId,
    this.currentUserIdProvider,
    this.onAuthenticate,
    this.onAuthenticationExpired,
    this.onOpenCart,
    this.onAddToCart,
    this.onChanged,
  });

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  late final ListingApiClient _client;
  late final bool _ownsClient;
  int? _currentUserId;
  Listing? _listing;
  String? _error;
  bool _loading = true;
  bool _deleting = false;
  bool _addingToCart = false;
  int _quantity = 1;
  int _request = 0;

  bool get _canManage => _listing != null && _currentUserId != null && _listing!.sellerId == _currentUserId;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? ListingApiClient(listEndpoint: ApiConfig.listingsEndpoint);
    _currentUserId = widget.currentUserId ?? widget.currentUserIdProvider?.call();
    _load();
  }

  @override
  void didUpdateWidget(covariant ListingDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserId != widget.currentUserId) {
      _currentUserId = widget.currentUserId ?? widget.currentUserIdProvider?.call();
      _load();
    }
  }

  @override
  void dispose() {
    _request++;
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final listing = await _client.fetchListing(widget.listingId);
      if (!mounted || request != _request) return;
      setState(() {
        _listing = listing;
        _quantity = listing.stock > 0 ? _quantity.clamp(1, listing.stock) : 1;
        _loading = false;
      });
    } on ListingApiException catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Detail pakaian belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _handleAuthExpired() async {
    await widget.onAuthenticationExpired?.call();
    if (!mounted) return;
    setState(() => _currentUserId = null);
  }

  Future<void> _handleAuthenticate() async {
    final authenticate = widget.onAuthenticate;
    if (authenticate == null) return;
    final signedIn = await authenticate();
    if (!mounted || !signedIn) return;
    setState(() => _currentUserId = widget.currentUserIdProvider?.call() ?? _currentUserId);
    await _load();
  }

  Future<void> _openEditForm() async {
    final current = _listing;
    if (current == null || _deleting) return;
    final updated = await Navigator.push<Listing>(
      context,
      MaterialPageRoute<Listing>(
        builder: (_) => ListingFormScreen(
          client: _client,
          listing: current,
          onAuthenticate: widget.onAuthenticate,
          onAuthenticationExpired: _handleAuthExpired,
        ),
      ),
    );
    if (!mounted) return;
    if (widget.currentUserIdProvider != null) {
      final latestUserId = widget.currentUserIdProvider!();
      if (latestUserId != _currentUserId) {
        setState(() => _currentUserId = latestUserId);
      }
    }
    if (updated == null) return;
    setState(() {
      _listing = updated;
      _quantity = updated.stock > 0 ? _quantity.clamp(1, updated.stock) : 1;
    });
    widget.onChanged?.call();
  }

  Future<void> _confirmDelete() async {
    final current = _listing;
    if (current == null || _deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus listing?'),
        content: Text('Listing "${current.name}" akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await _client.deleteListing(current.id);
      if (!mounted) return;
      widget.onChanged?.call();
      Navigator.pop(context);
    } on ListingApiException catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      if (error.isAuthError) {
        await _handleAuthExpired();
        if (!mounted) return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          action: error.isAuthError && widget.onAuthenticate != null
              ? SnackBarAction(label: 'Masuk', onPressed: _handleAuthenticate)
              : null,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Listing belum dapat dihapus. Coba lagi.')));
    }
  }

  void _showCartUnavailable() {
    if (widget.onOpenCart != null) {
      widget.onOpenCart!();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Keranjang belum tersedia.')));
  }

  Future<void> _addToCart() async {
    final current = _listing;
    if (current == null || !current.isAvailable || current.stock <= 0 || _addingToCart || _canManage) return;

    if (widget.onAddToCart == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$_quantity × ${current.name} ditambahkan ke keranjang.')));
      return;
    }

    if (_currentUserId == null && widget.onAuthenticate != null) {
      await _handleAuthenticate();
      if (!mounted || _currentUserId == null || _canManage) return;
    }

    setState(() => _addingToCart = true);
    try {
      await widget.onAddToCart!(current.id, _quantity);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$_quantity × ${current.name} berhasil ditambahkan ke keranjang.'),
          duration: const Duration(seconds: 2),
        ),
      );
      widget.onOpenCart?.call();
    } catch (error) {
      if (!mounted) return;
      final latestUserId = widget.currentUserIdProvider?.call();
      final authCleared = widget.currentUserIdProvider != null && latestUserId == null;
      if (authCleared && _currentUserId != null) {
        setState(() => _currentUserId = null);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          action: authCleared && widget.onAuthenticate != null
              ? SnackBarAction(label: 'Masuk', onPressed: _handleAuthenticate)
              : null,
        ),
      );
    } finally {
      if (mounted) setState(() => _addingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _DetailPalette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: ColoredBox(
                color: _DetailPalette.canvas,
                child: RefreshIndicator(
                  color: _DetailPalette.ink,
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    children: [
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(child: CircularProgressIndicator(color: _DetailPalette.ink)),
                        )
                      else if (_error != null) ...[
                        const SizedBox(height: 32),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _DetailPalette.muted),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
                        ),
                      ] else if (_listing != null) ...[
                        _buildDetailCard(_listing!),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (!_loading && _error == null && _listing != null) _buildPurchaseBar(_listing!),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        color: _DetailPalette.surface,
        border: Border(bottom: BorderSide(color: _DetailPalette.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () => Navigator.maybePop(context),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset('assets/img/back-icon.svg', width: 18, height: 18),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          'Jelajahi item',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _DetailPalette.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (_canManage) ...[
            IconButton(
              tooltip: 'Edit listing',
              onPressed: _deleting ? null : _openEditForm,
              visualDensity: VisualDensity.compact,
              color: _DetailPalette.ink,
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Hapus listing',
              onPressed: _deleting ? null : _confirmDelete,
              visualDensity: VisualDensity.compact,
              color: _DetailPalette.ink,
              icon: const Icon(Icons.delete_outline, size: 20),
            ),
            const SizedBox(width: 4),
          ],
          Material(
            color: _DetailPalette.pillFill,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: _showCartUnavailable,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: _DetailPalette.pillBorder),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset('assets/img/cart-icon.svg', width: 15, height: 15),
                    const SizedBox(width: 5),
                    const Text(
                      'Keranjang',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _DetailPalette.ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailCard(Listing listing) {
    return Container(
      decoration: BoxDecoration(
        color: _DetailPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _DetailPalette.cardBorder),
        boxShadow: const [BoxShadow(color: Color(0x0F263B2E), blurRadius: 12, offset: Offset(0, 3))],
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 224,
              width: double.infinity,
              child: ListingImage(imageUrl: listing.imageUrl, iconSize: 48),
            ),
          ),
          const SizedBox(height: 14),
          _buildOverviewSection(listing),
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: _DetailPalette.cardBorder),
          const SizedBox(height: 14),
          _buildSpecificationsSection(listing),
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: _DetailPalette.cardBorder),
          const SizedBox(height: 14),
          _buildSellerSection(listing),
        ],
      ),
    );
  }

  Widget _buildOverviewSection(Listing listing) {
    final description = listing.description.trim();
    final hasPrice = listing.price != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          listing.name,
          style: const TextStyle(fontFamily: 'serif', fontSize: 26, height: 30 / 26, color: _DetailPalette.ink),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                formatListingPrice(listing.price),
                style: TextStyle(
                  fontSize: hasPrice ? 20 : 15,
                  height: 24 / 20,
                  fontWeight: FontWeight.w700,
                  color: _DetailPalette.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(_availabilityText(listing), style: const TextStyle(fontSize: 11, color: _DetailPalette.muted)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          description.isEmpty ? 'Penjual belum menambahkan deskripsi.' : description,
          style: const TextStyle(fontSize: 12, height: 18 / 12, color: _DetailPalette.muted),
        ),
      ],
    );
  }

  Widget _buildSpecificationsSection(Listing listing) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Spesifikasi produk',
          style: TextStyle(fontFamily: 'serif', fontSize: 20, height: 24 / 20, color: _DetailPalette.ink),
        ),
        const SizedBox(height: 10),
        _specRow('Kategori', formatListingLabel(listing.category, fallback: 'Tidak dicantumkan')),
        _specRow('Merek', _orUnspecified(listing.brand)),
        _specRow('Kondisi', formatListingLabel(listing.condition, fallback: 'Tidak dicantumkan')),
        _specRow('Bahan', _orUnspecified(listing.material)),
        _specRow('Gaya', _orUnspecified(listing.style)),
        _specRow('Ukuran', _orUnspecified(listing.size), isLast: true),
      ],
    );
  }

  Widget _buildSellerSection(Listing listing) {
    final sellerName = listing.sellerName.trim();
    final displaySellerName = sellerName.isEmpty ? 'Anggota WearBack' : sellerName;
    final location = listing.location.trim();
    final email = listing.contactEmail?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tentang penjual',
          style: TextStyle(fontFamily: 'serif', fontSize: 20, height: 24 / 20, color: _DetailPalette.ink),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: _DetailPalette.ink, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                _sellerInitials(displaySellerName),
                style: const TextStyle(fontFamily: 'serif', fontSize: 15, color: Colors.white),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displaySellerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 16 / 12,
                      fontWeight: FontWeight.w600,
                      color: _DetailPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    location.isEmpty ? 'Lokasi belum dicantumkan' : location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, height: 14 / 11, color: _DetailPalette.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (email == null) ...[
          const Text(
            'Login untuk melihat kontak penjual.',
            style: TextStyle(fontSize: 11, color: _DetailPalette.muted),
          ),
          if (widget.onAuthenticate != null && _currentUserId == null) ...[
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: _handleAuthenticate,
              style: OutlinedButton.styleFrom(
                foregroundColor: _DetailPalette.ink,
                side: const BorderSide(color: _DetailPalette.cardBorder),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              child: const Text('Masuk'),
            ),
          ],
        ] else if (email.isEmpty)
          const Text(
            'Penjual belum mencantumkan email kontak.',
            style: TextStyle(fontSize: 11, color: _DetailPalette.muted),
          )
        else ...[
          const Text('Kontak penjual', style: TextStyle(fontSize: 11, color: _DetailPalette.muted)),
          const SizedBox(height: 2),
          SelectableText(
            email,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _DetailPalette.ink),
          ),
        ],
      ],
    );
  }

  Widget _buildPurchaseBar(Listing listing) {
    final canAddToCart = listing.isAvailable && listing.stock > 0 && !_canManage;
    final canDecrement = canAddToCart && !_addingToCart && _quantity > 1;
    final canIncrement = canAddToCart && !_addingToCart && _quantity < listing.stock;

    return Container(
      decoration: const BoxDecoration(
        color: _DetailPalette.surface,
        border: Border(top: BorderSide(color: _DetailPalette.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: _DetailPalette.surface,
              border: Border.all(color: _DetailPalette.cardBorder),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: canDecrement ? () => setState(() => _quantity--) : null,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Text(
                      '−',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: canDecrement ? _DetailPalette.ink : _DetailPalette.muted,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '$_quantity',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _DetailPalette.ink),
                  ),
                ),
                InkWell(
                  onTap: canIncrement ? () => setState(() => _quantity++) : null,
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Text(
                      '+',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: canIncrement ? _DetailPalette.ink : _DetailPalette.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: canAddToCart && !_addingToCart ? _addToCart : null,
              style: FilledButton.styleFrom(
                backgroundColor: _DetailPalette.ink,
                disabledBackgroundColor: _DetailPalette.pillBorder,
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              child: _addingToCart
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _canManage
                          ? 'Listing milikmu'
                          : canAddToCart
                          ? 'Tambah ke keranjang'
                          : _availabilityText(listing),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _specRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, height: 16 / 12, color: _DetailPalette.muted),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                height: 16 / 12,
                fontWeight: FontWeight.w600,
                color: _DetailPalette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _availabilityText(Listing listing) {
    if (listing.isAvailable) return 'Tersedia · ${listing.stock} stok';
    if (listing.stock == 0) return 'Stok habis';
    return 'Belum tersedia';
  }

  String _orUnspecified(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? 'Tidak dicantumkan' : trimmed;
  }

  String _sellerInitials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return 'WB';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
}
