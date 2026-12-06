import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import 'listing_detail_page.dart';
import 'listing_display.dart';
import 'listing_form_page.dart';

class CatalogPage extends StatefulWidget {
  final ListingApiClient? client;
  final int? currentUserId;

  const CatalogPage({super.key, this.client, this.currentUserId});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  late final ListingApiClient _client;
  late final bool _ownsClient;
  final TextEditingController _searchController = TextEditingController();
  ListingFilter _filter = const ListingFilter();
  ListingPage? _data;
  String? _error;
  bool _loading = true;
  int _page = 1;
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
      final data = await _client.fetchListings(page: page, filter: _filter);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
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

  void _updateFilter(ListingFilter next) {
    if (next.search == _filter.search &&
        next.category == _filter.category &&
        next.condition == _filter.condition) {
      return;
    }
    _filter = next;
    _load(1);
  }

  void _submitSearch() => _updateFilter(
    ListingFilter(
      search: _searchController.text.trim(),
      category: _filter.category,
      condition: _filter.condition,
    ),
  );

  void _resetFilters() {
    _searchController.clear();
    _updateFilter(const ListingFilter());
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.push<Listing>(
      context,
      MaterialPageRoute<Listing>(
        builder: (_) => ListingFormPage(client: _client),
      ),
    );
    if (!mounted || created == null) return;
    _load(1);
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
              if (widget.currentUserId != null)
                FilledButton.icon(
                  onPressed: _openCreateForm,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Jual'),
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
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submitSearch(),
            decoration: InputDecoration(
              hintText: 'Cari nama pakaian...',
              isDense: true,
              border: const OutlineInputBorder(),
              prefixIcon: IconButton(
                tooltip: 'Cari',
                onPressed: _submitSearch,
                icon: const Icon(Icons.search),
              ),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                        _updateFilter(
                          ListingFilter(
                            category: _filter.category,
                            condition: _filter.condition,
                          ),
                        );
                      },
                      icon: const Icon(Icons.clear),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Semua'),
                    selected: _filter.category == null,
                    onSelected: (_) => _updateFilter(
                      ListingFilter(
                        search: _filter.search,
                        condition: _filter.condition,
                      ),
                    ),
                  ),
                ),
                for (final choice in ListingFilter.categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(choice.label),
                      selected: _filter.category == choice.value,
                      onSelected: (_) => _updateFilter(
                        ListingFilter(
                          search: _filter.search,
                          category: choice.value,
                          condition: _filter.condition,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Kondisi:'),
              const SizedBox(width: 8),
              DropdownButton<String?>(
                value: _filter.condition,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Semua'),
                  ),
                  for (final choice in ListingFilter.conditions)
                    DropdownMenuItem<String?>(
                      value: choice.value,
                      child: Text(choice.label),
                    ),
                ],
                onChanged: (value) => _updateFilter(
                  ListingFilter(
                    search: _filter.search,
                    category: _filter.category,
                    condition: value,
                  ),
                ),
              ),
              const Spacer(),
              if (_filter.isActive)
                TextButton(
                  onPressed: _resetFilters,
                  child: const Text('Reset'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null) ...[
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Center(
              child: OutlinedButton(
                onPressed: () => _load(_page),
                child: const Text('Coba lagi'),
              ),
            ),
          ] else if (_data != null) ...[
            Text('${_data!.count} pakaian', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (_data!.listings.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    Text(
                      _filter.isActive
                          ? 'Tidak ada pakaian yang sesuai dengan pencarian atau filter.'
                          : 'Belum ada pakaian yang ditampilkan.',
                      textAlign: TextAlign.center,
                    ),
                    if (_filter.isActive) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _resetFilters,
                        child: const Text('Reset filter'),
                      ),
                    ],
                  ],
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
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ListingDetailPage(
                listingId: listing.id,
                client: _client,
                currentUserId: widget.currentUserId,
                onChanged: () => _load(_page),
              ),
            ),
          );
        },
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
                  child: ListingImage(imageUrl: listing.imageUrl),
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
                      '${formatListingLabel(listing.category)} · ${formatListingLabel(listing.condition)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatListingPrice(listing.price),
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
      ),
    );
  }
}
