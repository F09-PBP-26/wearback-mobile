import 'package:http/http.dart' as http;

class AuthenticatedRequestException implements Exception {
  const AuthenticatedRequestException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract interface class AuthenticatedSession {
  bool get isAuthenticated;

  Future<http.Response> get(Uri uri);

  Future<http.Response> postJson(Uri uri, {required Map<String, dynamic> body});

  Future<http.Response> delete(Uri uri);
}
