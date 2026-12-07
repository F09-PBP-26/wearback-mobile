/// Model untuk menyimpan informasi titik layanan drop-off.
class DropoffPlace {
  final int id;
  final String name;
  final double latitude;
  final double longitude;
  final String address;
  final double distanceInMeters;

  const DropoffPlace({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.distanceInMeters,
  });
}
