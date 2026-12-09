import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';
import 'package:wearback_mobile/features/listings/screens/listing_detail_screen.dart';
import 'package:wearback_mobile/features/listings/screens/listing_form_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/listings/widgets/catalog_item_card.dart';

class _CatalogPalette {
  static const Color surface = Colors.white;
  static const Color canvas = Color(0xFFFAEEE8);
  static const Color border = Color(0xFFE5EBE6);
  static const Color cardBorder = Color(0xFFE1E6DF);
  static const Color searchFill = Color(0xFFE4EAE5);
  static const Color searchBorder = Color(0xFFBFC7C1);
  static const Color searchHint = Color(0xFF777675);
  static const Color primary = Color(0xFF28392F);
  static const Color ink = Color(0xFF263D30);
  static const Color muted = Color(0xFF69756B);
  static const Color accent = Color(0xFFC45E2A);
}

class CatalogScreen extends StatefulWidget {
  final ListingApiClient? client;
  final int? currentUserId;
  final int? Function()? currentUserIdProvider;
  final String? defaultLocation;
  final String? defaultContactEmail;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;
  final VoidCallback? onOpenCart;
  final Future<void> Function(int listingId, int quantity)? onAddToCart;

  const CatalogScreen({
    super.key,
    this.client,
    this.currentUserId,
    this.currentUserIdProvider,
    this.defaultLocation,
    this.defaultContactEmail,
    this.onAuthenticate,
    this.onAuthenticationExpired,
    this.onOpenCart,
    this.onAddToCart,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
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
    _client = widget.client ?? ListingApiClient(listEndpoint: ApiConfig.listingsEndpoint);
    _load(1);
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserId != widget.currentUserId) {
      _load(_page);
    }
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
    if (next.search == _filter.search && next.category == _filter.category && next.condition == _filter.condition) {
      return;
    }
    _filter = next;
    _load(1);
  }

  void _submitSearch() => _updateFilter(
    ListingFilter(search: _searchController.text.trim(), category: _filter.category, condition: _filter.condition),
  );

  void _resetFilters() {
    _searchController.clear();
    _updateFilter(const ListingFilter());
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.push<Listing>(
      context,
      MaterialPageRoute<Listing>(
        builder: (_) => ListingFormScreen(
          client: _client,
          initialLocation: widget.defaultLocation,
          initialContactEmail: widget.defaultContactEmail,
          onAuthenticate: widget.onAuthenticate,
          onAuthenticationExpired: widget.onAuthenticationExpired,
        ),
      ),
    );
    if (!mounted || created == null) return;
    await _load(1);
  }

  void _openDetail(Listing listing) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ListingDetailScreen(
          listingId: listing.id,
          client: _client,
          currentUserId: widget.currentUserId,
          currentUserIdProvider: widget.currentUserIdProvider,
          onAuthenticate: widget.onAuthenticate,
          onAuthenticationExpired: widget.onAuthenticationExpired,
          onOpenCart: widget.onOpenCart,
          onAddToCart: widget.onAddToCart,
          onChanged: () => _load(_page),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: ColoredBox(
            color: _CatalogPalette.canvas,
            child: RefreshIndicator(
              color: _CatalogPalette.primary,
              onRefresh: () => _load(_page),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildControlsRow(),
                    const SizedBox(height: 14),
                    _buildCategoryChips(),
                    const SizedBox(height: 14),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator(color: _CatalogPalette.primary)),
                      )
                    else if (_error != null)
                      _buildStatusCard(
                        icon: Icons.wifi_off_outlined,
                        message: _error!,
                        actionLabel: 'Coba lagi',
                        onAction: () => _load(_page),
                      )
                    else if (_data != null) ...[
                      if (_data!.listings.isEmpty)
                        _buildStatusCard(
                          icon: Icons.checkroom_outlined,
                          message: _filter.isActive
                              ? 'Tidak ada pakaian yang sesuai dengan pencarian atau filter.'
                              : 'Belum ada pakaian yang ditampilkan.',
                          actionLabel: _filter.isActive ? 'Reset filter' : null,
                          onAction: _filter.isActive ? _resetFilters : null,
                        )
                      else
                        GridView.builder(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _data!.listings.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 254,
                          ),
                          itemBuilder: (context, index) {
                            final listing = _data!.listings[index];
                            return CatalogItemCard(listing: listing, onTap: () => _openDetail(listing));
                          },
                        ),
                      if (_data!.hasPrevious || _data!.hasNext) ...[const SizedBox(height: 16), _buildPagination()],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        color: _CatalogPalette.surface,
        border: Border(bottom: BorderSide(color: _CatalogPalette.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/img/brand.svg',
                height: 28,
                alignment: Alignment.centerLeft,
                semanticsLabel: 'WearBack',
              ),
              const Spacer(),
              if (widget.currentUserId != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: FilledButton.icon(
                    onPressed: _openCreateForm,
                    style: FilledButton.styleFrom(
                      backgroundColor: _CatalogPalette.primary,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Jual'),
                  ),
                ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _loading ? null : () => _load(_page),
                visualDensity: VisualDensity.compact,
                color: _CatalogPalette.primary,
                icon: const Icon(Icons.refresh, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: _CatalogPalette.searchFill,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _CatalogPalette.searchBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submitSearch(),
                    style: const TextStyle(color: _CatalogPalette.ink, fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Cari di WearBack',
                      hintStyle: TextStyle(color: _CatalogPalette.searchHint, fontSize: 13),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.only(left: 14, right: 6, top: 10, bottom: 10),
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Hapus pencarian',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                      _updateFilter(ListingFilter(category: _filter.category, condition: _filter.condition));
                    },
                    icon: const Icon(Icons.clear, size: 16, color: _CatalogPalette.muted),
                  ),
                IconButton(
                  tooltip: 'Cari',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.only(right: 6),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: _submitSearch,
                  icon: SvgPicture.asset(
                    'assets/img/search.svg',
                    width: 15,
                    height: 15,
                    colorFilter: const ColorFilter.mode(_CatalogPalette.ink, BlendMode.srcIn),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsRow() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          height: 32,
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(
            color: _CatalogPalette.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _CatalogPalette.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: _filter.condition,
              isDense: true,
              borderRadius: BorderRadius.circular(8),
              dropdownColor: _CatalogPalette.surface,
              style: const TextStyle(color: _CatalogPalette.primary, fontSize: 11, fontWeight: FontWeight.w600),
              icon: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: SvgPicture.asset('assets/img/catalog-sort-chevron.svg', width: 14, height: 14),
              ),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Semua kondisi')),
                for (final choice in ListingFilter.conditions)
                  DropdownMenuItem<String?>(value: choice.value, child: Text(choice.label)),
              ],
              onChanged: (value) =>
                  _updateFilter(ListingFilter(search: _filter.search, category: _filter.category, condition: value)),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_loading && _error == null && _data != null)
              Text(
                '${_data!.count} pakaian',
                style: const TextStyle(color: _CatalogPalette.muted, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            if (_filter.isActive) ...[
              const SizedBox(width: 4),
              TextButton(
                onPressed: _resetFilters,
                style: TextButton.styleFrom(
                  foregroundColor: _CatalogPalette.accent,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                child: const Text('Reset'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildCategoryChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _CatalogFilterChip(
          label: 'Semua',
          selected: _filter.category == null,
          onTap: () => _updateFilter(ListingFilter(search: _filter.search, condition: _filter.condition)),
        ),
        for (final choice in ListingFilter.categories)
          _CatalogFilterChip(
            label: choice.label,
            selected: _filter.category == choice.value,
            onTap: () => _updateFilter(
              ListingFilter(search: _filter.search, category: choice.value, condition: _filter.condition),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusCard({
    required IconData icon,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: _CatalogPalette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _CatalogPalette.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: _CatalogPalette.muted),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _CatalogPalette.ink, fontSize: 13, height: 1.4),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: _CatalogPalette.primary,
                side: const BorderSide(color: _CatalogPalette.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(actionLabel),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPagination() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: _CatalogPalette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: _CatalogPalette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Halaman sebelumnya',
              visualDensity: VisualDensity.compact,
              color: _CatalogPalette.primary,
              onPressed: _data!.hasPrevious ? () => _load(_page - 1) : null,
              icon: const Icon(Icons.chevron_left, size: 20),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Halaman $_page',
                style: const TextStyle(color: _CatalogPalette.ink, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'Halaman berikutnya',
              visualDensity: VisualDensity.compact,
              color: _CatalogPalette.primary,
              onPressed: _data!.hasNext ? () => _load(_page + 1) : null,
              icon: const Icon(Icons.chevron_right, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CatalogFilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? _CatalogPalette.primary : _CatalogPalette.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? _CatalogPalette.primary : _CatalogPalette.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _CatalogPalette.primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
