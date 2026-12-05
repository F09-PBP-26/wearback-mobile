import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';

class CatalogPage extends StatefulWidget {
  final ListingApiClient? client;

  const CatalogPage({super.key, this.client});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  late final ListingApiClient _client;
  late final bool _ownsClient;
  ListingPage? _data;
  String? _error;
  bool _loading = true;
  int _page = 1;
  int _retryPage = 1;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client =
        widget.client ??
        ListingApiClient(listEndpoint: ApiConfig.listingsEndpoint);
    _load(1);
  }

  @override
  void dispose() {
    _request++;
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _load(int page) async {
    final request = ++_request;
    _retryPage = page;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _client.fetchListings(page: page);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _page = page;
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
        _error = 'Katalog belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () => _load(_page),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Jelajahi pakaian',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _loading ? null : () => _load(_page),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Temukan pakaian preloved dari penjual WearBack.'),
          const SizedBox(height: 20),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null) ...[
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Center(
              child: OutlinedButton(
                onPressed: () => _load(_retryPage),
                child: const Text('Coba lagi'),
              ),
            ),
          ] else if (_data != null) ...[
            Text('${_data!.count} pakaian', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (_data!.listings.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  'Belum ada pakaian yang ditampilkan.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final listing in _data!.listings) _listingCard(listing),
            if (_data!.hasPrevious || _data!.hasNext)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Halaman sebelumnya',
                    onPressed: _data!.hasPrevious
                        ? () => _load(_page - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Halaman $_page'),
                  IconButton(
                    tooltip: 'Halaman berikutnya',
                    onPressed: _data!.hasNext ? () => _load(_page + 1) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _listingCard(Listing listing) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 88,
                height: 100,
                child: listing.imageUrl.isEmpty
                    ? _imagePlaceholder()
                    : Image.network(
                        listing.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _imagePlaceholder(),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_label(listing.category)} · ${_label(listing.condition)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatPrice(listing.price),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listing.isAvailable ? 'Tersedia' : 'Tidak tersedia',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => const ColoredBox(
    color: Color(0xFFE6E9E3),
    child: Center(child: Icon(Icons.checkroom_outlined, size: 36)),
  );

  String _label(String value) {
    if (value.isEmpty) return 'Tidak diketahui';
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return '${word[0].toUpperCase()}${word.substring(1)}';
        })
        .join(' ');
  }

  String _formatPrice(String? price) {
    if (price == null) return 'Harga belum tersedia';
    final parts = price.split('.');
    final digits = parts.first;
    final groups = <String>[];
    for (var end = digits.length; end > 0; end -= 3) {
      final start = end >= 3 ? end - 3 : 0;
      groups.insert(0, digits.substring(start, end));
    }
    final decimal = parts.length > 1 && parts[1] != '00' ? ',${parts[1]}' : '';
    return 'Rp${groups.join('.')}$decimal';
  }
}
