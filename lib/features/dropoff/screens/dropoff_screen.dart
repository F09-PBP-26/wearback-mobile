import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:wearback_mobile/core/network/authenticated_session.dart';
import 'package:wearback_mobile/features/dropoff/models/saved_dropoff.dart';
import 'package:wearback_mobile/features/dropoff/services/dropoff_api_service.dart';
import 'package:wearback_mobile/features/dropoff/services/dropoff_service.dart';

class DropoffScreen extends StatefulWidget {
  const DropoffScreen({required this.session, this.apiService, this.locationService, super.key});

  final AuthenticatedSession session;
  final DropoffApiService? apiService;
  final DropoffService? locationService;

  @override
  State<DropoffScreen> createState() => _DropoffScreenState();
}

class _DropoffScreenState extends State<DropoffScreen> {
  static const _initialCenter = LatLng(-6.2, 106.816666);

  late final DropoffApiService _apiService = widget.apiService ?? DropoffApiService(session: widget.session);
  late final DropoffService _locationService = widget.locationService ?? DropoffService();
  late final bool _ownsLocationService = widget.locationService == null;

  final _mapController = MapController();
  final _nameController = TextEditingController(text: 'Alamat Drop-off');
  final _addressController = TextEditingController();

  List<SavedDropoff> _savedDropoffs = const [];
  LatLng? _selectedPoint;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isResolvingAddress = false;
  String? _loadError;
  String? _addressError;
  int _geocodeRequestId = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSavedDropoffs());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    if (_ownsLocationService) _locationService.close();
    super.dispose();
  }

  Future<void> _loadSavedDropoffs() async {
    setState(() {
      _isLoading = true;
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectPoint(LatLng point) async {
    final requestId = ++_geocodeRequestId;
    setState(() {
      _selectedPoint = point;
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

  void _focusSavedDropoff(SavedDropoff dropoff) {
    final point = LatLng(dropoff.latitude, dropoff.longitude);
    setState(() {
      _selectedPoint = point;
      _nameController.text = dropoff.name;
      _addressController.text = dropoff.address;
      _addressError = null;
    });
    _mapController.move(point, 15);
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lokasi Drop-off & Pengiriman')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Pilih titik alamat pemesan pada peta', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 320,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: FlutterMap(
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
                  ),
                  if (_selectedPoint case final point?)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 44,
                          height: 44,
                          child: const Icon(Icons.location_pin, color: Colors.red, size: 42),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_selectedPoint case final point?)
            Text(
              'Koordinat: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            Text('Ketuk peta untuk memilih titik alamat.', style: Theme.of(context).textTheme.bodySmall),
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
            label: const Text('Pilih / Simpan Lokasi Ini'),
          ),
          const SizedBox(height: 24),
          Text('Alamat tersimpan', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _buildSavedDropoffs(),
        ],
      ),
    );
  }

  Widget _buildSavedDropoffs() {
    if (_isLoading) {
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
              leading: const Icon(Icons.place_outlined),
              title: Text(dropoff.name),
              subtitle: Text(dropoff.address),
              onTap: () => _focusSavedDropoff(dropoff),
            ),
          ),
      ],
    );
  }
}
