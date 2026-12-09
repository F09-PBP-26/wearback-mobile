class AuthUser {
  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String location;

  const AuthUser({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.location,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final firstName = json['first_name']?.toString() ?? '';
    final lastName = json['last_name']?.toString() ?? '';
    final username = json['username']?.toString() ?? '';

    return AuthUser(
      id: _readId(json['id']),
      username: username,
      email: json['email']?.toString() ?? '',
      firstName: firstName,
      lastName: lastName,
      fullName: json['full_name']?.toString() ?? '$firstName $lastName'.trim(),
      location: json['location']?.toString() ?? '',
    );
  }

  static int _readId(dynamic value) {
    final id = value is int
        ? value
        : value is String
        ? int.tryParse(value)
        : null;
    if (id == null || id < 1) throw const FormatException('ID pengguna tidak valid.');
    return id;
  }
}
