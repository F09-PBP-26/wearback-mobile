import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import 'listing_display.dart';
import 'listing_form_page.dart';

class ListingDetailPage extends StatefulWidget {
  final int listingId;
  final ListingApiClient? client;
  final int? currentUserId;
  final VoidCallback? onChanged;

  const ListingDetailPage({
    super.key,
    required this.listingId,
    this.client,
    this.currentUserId,
    this.onChanged,
  });

  @override
  State<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends State<ListingDetailPage> {
  late final ListingApiClient _client;
  late final bool _ownsClient;
  Listing? _listing;
  String? _error;
  bool _loading = true;
  bool _deleting = false;
  int _request = 0;

  bool get _canManage =>
      _listing != null && _listing!.sellerId == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client =
        widget.client ??
        ListingApiClient(listEndpoint: ApiConfig.listingsEndpoint);
    _load();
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

  Future<void> _openEditForm() async {
    final current = _listing;
    if (current == null || _deleting) return;
    final updated = await Navigator.push<Listing>(
      context,
      MaterialPageRoute<Listing>(
        builder: (_) => ListingFormPage(client: _client, listing: current),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() => _listing = updated);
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
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Listing belum dapat dihapus. Coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _listing?.name ?? 'Detail pakaian',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_canManage) ...[
            IconButton(
              tooltip: 'Edit listing',
              onPressed: _deleting ? null : _openEditForm,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Hapus listing',
              onPressed: _deleting ? null : _confirmDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null) ...[
                const SizedBox(height: 32),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Center(
                  child: OutlinedButton(
                    onPressed: _load,
                    child: const Text('Coba lagi'),
                  ),
                ),
              ] else if (_listing != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: ListingImage(
                      imageUrl: _listing!.imageUrl,
                      iconSize: 48,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _overviewCard(_listing!),
                const SizedBox(height: 12),
                _specificationsCard(_listing!),
                const SizedBox(height: 12),
                _sellerCard(_listing!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _overviewCard(Listing listing) {
    final theme = Theme.of(context);
    final description = listing.description.trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(listing.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              formatListingPrice(listing.price),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(_availabilityText(listing), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            Text(
              description.isEmpty
                  ? 'Penjual belum menambahkan deskripsi.'
                  : description,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _specificationsCard(Listing listing) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Spesifikasi produk', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _specRow(
              'Kategori',
              formatListingLabel(
                listing.category,
                fallback: 'Tidak dicantumkan',
              ),
            ),
            _specRow('Merek', _orUnspecified(listing.brand)),
            _specRow(
              'Kondisi',
              formatListingLabel(
                listing.condition,
                fallback: 'Tidak dicantumkan',
              ),
            ),
            _specRow('Bahan', _orUnspecified(listing.material)),
            _specRow('Gaya', _orUnspecified(listing.style)),
            _specRow('Ukuran', _orUnspecified(listing.size), isLast: true),
          ],
        ),
      ),
    );
  }

  Widget _sellerCard(Listing listing) {
    final theme = Theme.of(context);
    final sellerName = listing.sellerName.trim();
    final location = listing.location.trim();
    final email = listing.contactEmail?.trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tentang penjual', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              sellerName.isEmpty ? 'Anggota WearBack' : sellerName,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              location.isEmpty ? 'Lokasi belum dicantumkan' : location,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (email == null)
              Text(
                'Login untuk melihat kontak penjual.',
                style: theme.textTheme.bodySmall,
              )
            else if (email.isEmpty)
              Text(
                'Penjual belum mencantumkan email kontak.',
                style: theme.textTheme.bodySmall,
              )
            else ...[
              Text('Kontak penjual', style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              SelectableText(email),
            ],
          ],
        ),
      ),
    );
  }

  Widget _specRow(String label, String value, {bool isLast = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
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
}
