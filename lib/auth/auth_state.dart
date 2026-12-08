import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';

class AuthState extends ChangeNotifier {
  AuthState({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String? _token;

  String? get token => _token;
  bool get isLoggedIn => _token != null;

  void loginAsTester(String token) {
    _token = token;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final response = await _client.post(
      ApiConfig.resolveEndpoint('/api/v1/auth/login/'),
      headers: const {'Accept': 'application/json', 'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode != 200 || decoded['status'] != true) {
      throw Exception(decoded['message'] ?? 'Login gagal.');
    }

    _token = decoded['token'] as String?;

    if (_token == null || _token!.isEmpty) {
      throw Exception('Token tidak ditemukan pada response login.');
    }

    notifyListeners();
  }

  void logout() {
    _token = null;
    notifyListeners();
  }
}
