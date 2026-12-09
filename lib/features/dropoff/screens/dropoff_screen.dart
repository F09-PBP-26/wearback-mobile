import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/network/authenticated_session.dart';
import 'package:wearback_mobile/features/dropoff/models/dropoff_place.dart';
import 'package:wearback_mobile/features/dropoff/models/saved_dropoff.dart';
import 'package:wearback_mobile/features/dropoff/services/dropoff_api_service.dart';
import 'package:wearback_mobile/features/dropoff/services/dropoff_service.dart';
import 'package:wearback_mobile/features/dropoff/services/osm_tile_http_client.dart';

typedef DropoffCurrentLocationFetcher = Future<LatLng> Function();

class DropoffScreen extends StatefulWidget {
  const DropoffScreen({
    required this.session,
    this.apiService,
    this.locationService,
    this.currentLocationFetcher,
    super.key,
  });

  final AuthenticatedSession session;
  final DropoffApiService? apiService;
  final DropoffService? locationService;
  final DropoffCurrentLocationFetcher? currentLocationFetcher;

  @override
  State<DropoffScreen> createState() => _DropoffScreenState();
}

class _DropoffScreenState extends State<DropoffScreen> {
  static const _initialCenter = LatLng(-6.2, 106.816666);
  static const _maxDisplayedNearby = 6;

  late final DropoffApiService _apiService = widget.apiService ?? DropoffApiService(session: widget.session);
  late final DropoffService _locationService = widget.locationService ?? DropoffService();
  late final bool _ownsLocationService = widget.locationService == null;
  late final http.Client _tileHttpClient = createOsmTileHttpClient();
  late final TileProvider _tileProvider = NetworkTileProvider(
    httpClient: _tileHttpClient,
    headers: kIsWeb
        ? <String, String>{}
        : <String, String>{'User-Agent': 'WearBackMobile/1.0 (+${ApiConfig.baseUrl})', 'Referer': ApiConfig.baseUrl},
  );

  final _mapController = MapController();
  final _searchController = TextEditingController();
  final _nameController = TextEditingController(text: 'Alamat Drop-off');
  final _addressController = TextEditingController();

  List<SavedDropoff> _savedDropoffs = const [];
  List<DropoffPlace> _nearbyPlaces = const [];
  List<DropoffPlace> _searchResults = const [];
  final Set<int> _deletingIds = <int>{};

  LatLng _searchCenter = _initialCenter;
  LatLng? _selectedPoint;

  bool _isLoadingSaved = true;
  bool _isLoadingNearby = false;
  bool _isGettingLocation = false;
  bool _isSearching = false;
  bool _hasSearched = false;
  bool _isSaving = false;
  bool _isResolvingAddress = false;

  String? _loadError;
  String? _nearbyError;
  String? _searchError;
  String? _addressError;

  int _geocodeRequestId = 0;
  int _nearbyRequestId = 0;
  int _searchRequestId = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSavedDropoffs());
    unawaited(_initializeLocationAndNearby());
  }

  @override
  void dispose() {
    _mapController.dispose();
    _searchController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    if (_ownsLocationService) _locationService.close();
    _tileHttpClient.close();
    super.dispose();
  }

  void _moveMap(LatLng point, double zoom) {
    try {
      _mapController.move(point, zoom);
    } on Object {
      // Abaikan jika peta belum siap menerima perintah kamera (misalnya saat pengujian awal).
    }
  }

  Future<LatLng> _fetchCurrentLocation() async {
    final customFetcher = widget.currentLocationFetcher;
    if (customFetcher != null) {
      return customFetcher();
    }

    try {
      return await (() async {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          throw const DropoffLocationException('GPS perangkat belum aktif. Pilih lokasi secara manual pada peta.');
        }

        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied) {
          throw const DropoffLocationException('Izin lokasi ditolak. Pilih lokasi secara manual pada peta.');
        }
        if (permission == LocationPermission.deniedForever) {
          throw const DropoffLocationException('Izin lokasi ditolak permanen. Aktifkan melalui pengaturan.');
        }

        final position = await Geolocator.getCurrentPosition();
        return LatLng(position.latitude, position.longitude);
      })().timeout(const Duration(seconds: 8));
    } on DropoffLocationException {
      rethrow;
    } on TimeoutException {
      throw const DropoffLocationException('Gagal mendapatkan lokasi GPS tepat waktu. Pilih titik secara manual.');
    } on MissingPluginException {
      throw const DropoffLocationException('Layanan GPS tidak tersedia di perangkat ini.');
    } on PlatformException {
      throw const DropoffLocationException('Tidak dapat membaca lokasi GPS. Pilih titik secara manual pada peta.');
    }
  }

  Future<void> _initializeLocationAndNearby() async {
    var center = _initialCenter;
    setState(() => _isGettingLocation = true);
    try {
      final gpsPoint = await _fetchCurrentLocation();
      if (!mounted) return;
      center = gpsPoint;
      setState(() => _searchCenter = gpsPoint);
      if (_selectedPoint == null) {
        _moveMap(gpsPoint, 15);
      }
    } on DropoffLocationException {
      // Fallback ke Jakarta secara tenang agar pengguna tetap dapat memilih titik secara manual.
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }

    if (!mounted) return;
    await _loadNearbyPlaces(center);
  }

  Future<void> _useCurrentLocation() async {
    if (_isGettingLocation) return;
    setState(() => _isGettingLocation = true);
    try {
      final point = await _fetchCurrentLocation();
      if (!mounted) return;
      setState(() => _searchCenter = point);
      _moveMap(point, 16);
      await _selectPoint(point);
      if (!mounted) return;
      await _loadNearbyPlaces(point);
    } on DropoffLocationException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  Future<void> _loadSavedDropoffs() async {
    setState(() {
      _isLoadingSaved = true;
      _loadError = null;
    });
    try {
      final dropoffs = await _apiService.fetchSavedDropoffs();
      if (!mounted) return;
      setState(() => _savedDropoffs = dropoffs);
    } on DropoffApiException catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error.message);
    } finally {
      if (mounted) setState(() => _isLoadingSaved = false);
    }
  }

  Future<void> _loadNearbyPlaces(LatLng center) async {
    final requestId = ++_nearbyRequestId;
    setState(() {
      _isLoadingNearby = true;
      _nearbyError = null;
    });
    try {
      final places = await _locationService.getNearbyDropoffPlaces(
        latitude: center.latitude,
        longitude: center.longitude,
      );
      if (!mounted || requestId != _nearbyRequestId) return;
      setState(() => _nearbyPlaces = places);
    } on DropoffLocationException catch (error) {
      if (!mounted || requestId != _nearbyRequestId) return;
      setState(() => _nearbyError = error.message);
    } finally {
      if (mounted && requestId == _nearbyRequestId) {
        setState(() => _isLoadingNearby = false);
      }
    }
  }

  Future<void> _searchLocations() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = const [];
        _searchError = null;
        _hasSearched = false;
      });
      return;
    }

    final requestId = ++_searchRequestId;
    setState(() {
      _isSearching = true;
      _searchError = null;
      _hasSearched = true;
    });

    try {
      final results = await _locationService.searchPlaces(
        query,
        latitude: _searchCenter.latitude,
        longitude: _searchCenter.longitude,
      );
      if (!mounted || requestId != _searchRequestId) return;
      setState(() => _searchResults = results);
    } on DropoffLocationException catch (error) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchResults = const [];
        _searchError = error.message;
      });
    } finally {
      if (mounted && requestId == _searchRequestId) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _selectPoint(LatLng point) async {
    final requestId = ++_geocodeRequestId;
    setState(() {
      _selectedPoint = point;
      _searchCenter = point;
      _isResolvingAddress = true;
      _addressError = null;
    });

    try {
      final address = await _locationService.reverseGeocode(latitude: point.latitude, longitude: point.longitude);
      if (!mounted || requestId != _geocodeRequestId) return;
      _addressController.text = address;
    } on DropoffLocationException catch (error) {
      if (!mounted || requestId != _geocodeRequestId) return;
      setState(() => _addressError = error.message);
    } finally {
      if (mounted && requestId == _geocodeRequestId) {
        setState(() => _isResolvingAddress = false);
      }
    }
  }

  void _selectNearbyPlace(DropoffPlace place) {
    ++_geocodeRequestId;
    final point = LatLng(place.latitude, place.longitude);
    final hasAddress = place.address.trim().isNotEmpty && place.address != 'Alamat tidak tersedia';
    setState(() {
      _selectedPoint = point;
      _searchCenter = point;
      _nameController.text = place.name;
      _addressController.text = hasAddress ? place.address : '';
      _addressError = null;
      _isResolvingAddress = false;
    });
    _moveMap(point, 16);
    if (!hasAddress) {
      unawaited(_selectPoint(point));
    }
  }

  void _selectSearchResult(DropoffPlace place) {
    ++_geocodeRequestId;
    final point = LatLng(place.latitude, place.longitude);
    setState(() {
      _selectedPoint = point;
      _searchCenter = point;
      _nameController.text = place.name;
      _addressController.text = place.address;
      _addressError = null;
      _isResolvingAddress = false;
      _searchResults = const [];
      _searchError = null;
      _hasSearched = false;
    });
    _moveMap(point, 15);
    unawaited(_loadNearbyPlaces(point));
  }

  void _focusSavedDropoff(SavedDropoff dropoff) {
    ++_geocodeRequestId;
    final point = LatLng(dropoff.latitude, dropoff.longitude);
    setState(() {
      _selectedPoint = point;
      _searchCenter = point;
      _nameController.text = dropoff.name;
      _addressController.text = dropoff.address;
      _addressError = null;
      _isResolvingAddress = false;
    });
    _moveMap(point, 15);
  }

  Future<void> _saveDropoff() async {
    final point = _selectedPoint;
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();
    if (!widget.session.isAuthenticated) {
      _showMessage('Silakan masuk terlebih dahulu untuk menyimpan alamat drop-off.');
      return;
    }
    if (point == null || name.isEmpty || address.isEmpty) {
      _showMessage('Pilih titik pada peta dan lengkapi nama serta alamat drop-off.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _apiService.saveDropoff(name: name, address: address, latitude: point.latitude, longitude: point.longitude);
      await _loadSavedDropoffs();
      if (!mounted) return;
      _showMessage('Alamat drop-off berhasil disimpan.');
    } on DropoffApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteDropoff(SavedDropoff dropoff) async {
    if (!widget.session.isAuthenticated) {
      _showMessage('Silakan masuk terlebih dahulu untuk menghapus alamat drop-off.');
      return;
    }
    if (_deletingIds.contains(dropoff.id)) return;

    setState(() => _deletingIds.add(dropoff.id));
    try {
      await _apiService.deleteDropoff(dropoff.id);
      if (!mounted) return;
      setState(() => _savedDropoffs = _savedDropoffs.where((item) => item.id != dropoff.id).toList(growable: false));
      _showMessage('Alamat drop-off berhasil dihapus.');
    } on DropoffApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _deletingIds.remove(dropoff.id));
    }
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final markers = <Marker>[
      for (final place in _nearbyPlaces.take(_maxDisplayedNearby))
        Marker(
          point: LatLng(place.latitude, place.longitude),
          width: 36,
          height: 36,
          child: Tooltip(
            message: place.name,
            child: GestureDetector(
              onTap: () => _selectNearbyPlace(place),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.blue.shade700,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.local_shipping, color: Colors.white, size: 18),
              ),
            ),
          ),
        ),
      for (final dropoff in _savedDropoffs)
        Marker(
          point: LatLng(dropoff.latitude, dropoff.longitude),
          width: 36,
          height: 36,
          child: Tooltip(
            message: dropoff.name,
            child: GestureDetector(
              onTap: () => _focusSavedDropoff(dropoff),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.green.shade700,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.bookmark, color: Colors.white, size: 18),
              ),
            ),
          ),
        ),
      if (_selectedPoint case final point?)
        Marker(
          point: point,
          width: 44,
          height: 44,
          child: const Icon(Icons.location_pin, color: Colors.red, size: 42),
        ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Lokasi Drop-off & Pengiriman')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Pilih atau cari titik drop-off pada peta', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => unawaited(_searchLocations()),
                  decoration: InputDecoration(
                    hintText: 'Cari alamat atau titik drop-off...',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Bersihkan pencarian',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchResults = const [];
                                _searchError = null;
                                _hasSearched = false;
                              });
                            },
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _isSearching ? null : _searchLocations,
                child: _isSearching
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Cari'),
              ),
            ],
          ),
          _buildSearchFeedback(theme),
          const SizedBox(height: 12),
          SizedBox(
            key: const ValueKey('dropoff_map_container'),
            height: 320,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _initialCenter,
                      initialZoom: 13,
                      onTap: (_, point) => unawaited(_selectPoint(point)),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.wearback.mobile',
                        tileProvider: _tileProvider,
                      ),
                      if (markers.isNotEmpty) MarkerLayer(markers: markers),
                    ],
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Column(
                      children: [
                        FloatingActionButton.small(
                          heroTag: 'dropoff_current_location',
                          tooltip: 'Lokasi saya',
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black87,
                          onPressed: _isGettingLocation ? null : _useCurrentLocation,
                          child: _isGettingLocation
                              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location),
                        ),
                        const SizedBox(height: 8),
                        FloatingActionButton.small(
                          heroTag: 'dropoff_nearby_refresh',
                          tooltip: 'Cari titik drop-off terdekat',
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue.shade700,
                          onPressed: _isLoadingNearby
                              ? null
                              : () => unawaited(_loadNearbyPlaces(_selectedPoint ?? _searchCenter)),
                          child: const Icon(Icons.local_shipping_outlined),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 10, color: Colors.black87),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              const _LegendDot(color: Colors.red, label: 'Dipilih'),
              _LegendDot(color: Colors.blue.shade700, label: 'Titik terdekat'),
              _LegendDot(color: Colors.green.shade700, label: 'Tersimpan'),
            ],
          ),
          const SizedBox(height: 10),
          if (_selectedPoint case final point?)
            Text(
              'Koordinat: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
              style: theme.textTheme.bodySmall,
            )
          else
            Text('Ketuk peta untuk memilih titik alamat.', style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nama lokasi', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addressController,
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Alamat lengkap',
              border: const OutlineInputBorder(),
              helperText: _isResolvingAddress ? 'Mencari alamat...' : null,
              errorText: _addressError,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _isSaving ? null : _saveDropoff,
            icon: _isSaving
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Simpan Lokasi Drop-off'),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Titik drop-off terdekat',
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang titik terdekat',
                onPressed: _isLoadingNearby
                    ? null
                    : () => unawaited(_loadNearbyPlaces(_selectedPoint ?? _searchCenter)),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildNearbyPlaces(),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Alamat tersimpan',
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang alamat tersimpan',
                onPressed: _isLoadingSaved ? null : _loadSavedDropoffs,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildSavedDropoffs(),
        ],
      ),
    );
  }

  Widget _buildSearchFeedback(ThemeData theme) {
    if (_searchError case final error?) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
      );
    }
    if (_searchResults.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final result in _searchResults)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.search),
                  title: Text(result.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(result.address, maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => _selectSearchResult(result),
                ),
            ],
          ),
        ),
      );
    }
    if (_hasSearched && !_isSearching) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('Lokasi tidak ditemukan. Coba kata kunci lain.', style: theme.textTheme.bodySmall),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildNearbyPlaces() {
    if (_isLoadingNearby) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_nearbyError case final error?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error),
          TextButton.icon(
            onPressed: () => unawaited(_loadNearbyPlaces(_selectedPoint ?? _searchCenter)),
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    }
    if (_nearbyPlaces.isEmpty) {
      return const Text('Belum ada titik drop-off terdekat di sekitar area ini.');
    }

    return Column(
      children: [
        for (final place in _nearbyPlaces.take(_maxDisplayedNearby))
          Card(
            child: ListTile(
              leading: Icon(Icons.local_shipping_outlined, color: Colors.blue.shade700),
              title: Text(place.name),
              subtitle: Text('${place.address} • ${_formatDistance(place.distanceInMeters)}'),
              onTap: () => _selectNearbyPlace(place),
            ),
          ),
      ],
    );
  }

  Widget _buildSavedDropoffs() {
    if (_isLoadingSaved) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError case final error?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error),
          TextButton.icon(
            onPressed: _loadSavedDropoffs,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    }
    if (_savedDropoffs.isEmpty) {
      return const Text('Belum ada alamat tersimpan.');
    }

    return Column(
      children: [
        for (final dropoff in _savedDropoffs)
          Card(
            child: ListTile(
              leading: Icon(Icons.place_outlined, color: Colors.green.shade700),
              title: Text(dropoff.name),
              subtitle: Text(dropoff.address),
              onTap: () => _focusSavedDropoff(dropoff),
              trailing: IconButton(
                tooltip: 'Hapus alamat',
                onPressed: _deletingIds.contains(dropoff.id) ? null : () => unawaited(_deleteDropoff(dropoff)),
                icon: _deletingIds.contains(dropoff.id)
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.delete_outline),
              ),
            ),
          ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
