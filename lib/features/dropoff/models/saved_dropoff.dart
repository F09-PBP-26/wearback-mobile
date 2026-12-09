class SavedDropoff {
  const SavedDropoff({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.updatedAt,
  });

  final int id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime? updatedAt;

  factory SavedDropoff.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final latitude = json['latitude'];
    final longitude = json['longitude'];
    if (id is! int || latitude is! num || longitude is! num) {
      throw const FormatException('Data koordinat atau ID drop-off tidak valid.');
    }

    final rawUpdatedAt = json['updated_at']?.toString();
    return SavedDropoff(
      id: id,
      name: json['name']?.toString() ?? 'Alamat Drop-off',
      address: json['address']?.toString() ?? '',
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      updatedAt: rawUpdatedAt == null ? null : DateTime.tryParse(rawUpdatedAt),
    );
  }
}
