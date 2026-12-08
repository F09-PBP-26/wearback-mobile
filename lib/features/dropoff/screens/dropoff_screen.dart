
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class DropoffScreen extends StatefulWidget {
  const DropoffScreen({super.key});

  @override
  State<DropoffScreen> createState() => _DropoffScreenState();
}

class _DropoffScreenState extends State<DropoffScreen> {
  final MapController _mapController = MapController();

  // Lokasi default Jakarta.
  LatLng _selectedLocation =
      const LatLng(-6.200000, 106.816666);

  String _address = 'Pilih titik lokasi pada peta';

  bool _isLoadingAddress = false;
  bool _isGettingLocation = true;

  // Mencegah hasil pencarian alamat lama menimpa hasil terbaru.
  int _addressRequestId = 0;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  // Mengambil lokasi GPS pengguna.
  Future<void> _getCurrentLocation() async {
    if (!mounted) return;

    setState(() {
      _isGettingLocation = true;
    });

    try {
      final serviceEnabled =
          await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception('GPS perangkat belum aktif.');
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception('Izin lokasi ditolak.');
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Izin lokasi ditolak permanen. '
          'Aktifkan melalui pengaturan.',
        );
      }

      final position =
          await Geolocator.getCurrentPosition();

      if (!mounted) return;

      final location = LatLng(
        position.latitude,
        position.longitude,
      );

      setState(() {
        _selectedLocation = location;
        _isGettingLocation = false;
      });

      _mapController.move(location, 16);

      await _getAddress(location);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isGettingLocation = false;
        _address = 'Pilih lokasi pada peta secara manual';
        _isLoadingAddress = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  // Mengubah koordinat menjadi alamat menggunakan Nominatim.
  Future<void> _getAddress(LatLng location) async {
    final requestId = ++_addressRequestId;

    if (!mounted) return;

    setState(() {
      _isLoadingAddress = true;
      _address = 'Mencari alamat...';
    });

    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'format': 'jsonv2',
          'lat': location.latitude.toString(),
          'lon': location.longitude.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'User-Agent': 'WearBackMobile/1.0',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Gagal mendapatkan alamat.');
      }

      final data =
          jsonDecode(response.body) as Map<String, dynamic>;

      final address =
          data['display_name']?.toString() ??
          'Alamat tidak ditemukan';

      if (!mounted || requestId != _addressRequestId) {
        return;
      }

      setState(() {
        _address = address;
        _isLoadingAddress = false;
      });
    } catch (e) {
      if (!mounted || requestId != _addressRequestId) {
        return;
      }

      setState(() {
        _address =
            'Alamat tidak tersedia. Coba pilih titik lain.';
        _isLoadingAddress = false;
      });
    }
  }

  // Dipanggil ketika pengguna mengetuk peta.
  void _onMapTap(
    TapPosition tapPosition,
    LatLng location,
  ) {
    setState(() {
      _selectedLocation = location;
    });

    _getAddress(location);
  }

  // Mengirim data lokasi ke halaman sebelumnya.
  void _selectLocation() {
    if (_isLoadingAddress ||
        _isGettingLocation ||
        _address.startsWith('Pilih titik') ||
        _address.startsWith('Pilih lokasi') ||
        _address.startsWith('Mencari alamat') ||
        _address.startsWith('Alamat tidak tersedia') ||
        _address == 'Alamat tidak ditemukan') {
      return;
    }

    final Map<String, dynamic> result = {
      'latitude': _selectedLocation.latitude,
      'longitude': _selectedLocation.longitude,
      'address': _address,
    };

    Navigator.pop<Map<String, dynamic>>(
      context,
      result,
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih Lokasi Drop-off'),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Peta dengan tinggi terbatas.
            SizedBox(
              height: 420,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedLocation,
                      initialZoom: 15,
                      onTap: _onMapTap,
                    ),
                    children: [
                      // Gambar peta dari OpenStreetMap.
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName:
                            'com.example.wearback_mobile',
                      ),

                      // Marker lokasi yang dipilih.
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedLocation,
                            width: 50,
                            height: 50,
                            child: const Icon(
                              Icons.location_pin,
                              color: Colors.red,
                              size: 45,
                            ),
                          ),
                        ],
                      ),

                      // Atribusi OpenStreetMap.
                      SimpleAttributionLayer(
                        builder: (context) {
                          return const Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(
                              fontSize: 10,
                              backgroundColor: Colors.white,
                            ),
                          );
                        },
                      ),
                    ],
                  ),

                  // Tombol kembali ke lokasi GPS.
                  Positioned(
                    right: 16,
                    top: 16,
                    child: FloatingActionButton.small(
                      heroTag: 'current_location',
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      onPressed: _isGettingLocation
                          ? null
                          : _getCurrentLocation,
                      child: const Icon(Icons.my_location),
                    ),
                  ),
                ],
              ),
            ),

            // Informasi alamat di bawah peta.
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                elevation: 3,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alamat Drop-off',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      if (_isLoadingAddress)
                        const LinearProgressIndicator(),

                      const SizedBox(height: 8),

                      Text(
                        _address,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 16),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed:
                              _isLoadingAddress ||
                                      _isGettingLocation ||
                                      _address.startsWith('Pilih titik') ||
                                      _address.startsWith('Pilih lokasi') ||
                                      _address.startsWith('Mencari alamat') ||
                                      _address.startsWith('Alamat tidak tersedia') ||
                                      _address == 'Alamat tidak ditemukan'
                                  ? null
                                  : _selectLocation,
                          child: const Text('Pilih Lokasi Ini'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
