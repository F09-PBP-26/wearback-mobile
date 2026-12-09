import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/config/api_http_client.dart';
import 'package:wearback_mobile/features/account/models/auth_user.dart';

abstract interface class SessionCookieStore {
  Future<String?> read();
  Future<void> write(String cookieHeader);
  Future<void> clear();
}

class MemorySessionCookieStore implements SessionCookieStore {
  String? _cookieHeader;

  @override
  Future<String?> read() async => _cookieHeader;

  @override
  Future<void> write(String cookieHeader) async => _cookieHeader = cookieHeader;

  @override
  Future<void> clear() async => _cookieHeader = null;
}

class AuthApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;

  const AuthApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

class AuthApiClient {
  final http.Client _client;
  final SessionCookieStore _cookieStore;
  final Duration timeout;
  final Map<String, String> _cookies = {};
  Future<void>? _cookiesLoaded;

  AuthApiClient({http.Client? client, SessionCookieStore? cookieStore, this.timeout = const Duration(seconds: 15)})
    : _client = client ?? createApiHttpClient(),
      _cookieStore = cookieStore ?? MemorySessionCookieStore();

  void close() => _client.close();

  Future<AuthUser> login({required String email, required String password}) async {
    await clearSession();
    final data = await _sendJson(
      'POST',
      ApiConfig.loginEndpoint,
      body: {'email': email.trim(), 'password': password},
      expectedStatus: 200,
      isLogin: true,
    );
    _parseUser(data);
    await _loadCookies();
    if (!kIsWeb && !_cookies.containsKey('sessionid')) {
      throw const AuthApiException('Login berhasil, tetapi sesi belum terbentuk. Silakan coba masuk kembali.');
    }
    try {
      return await fetchProfile();
    } on AuthApiException catch (error) {
      await clearSession();
      if (error.statusCode == 401 || error.statusCode == 403) {
        throw const AuthApiException('Sesi login tidak valid. Silakan masuk kembali.', statusCode: 401);
      }
      rethrow;
    } catch (_) {
      await clearSession();
      rethrow;
    }
  }

  Future<void> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String location,
  }) async {
    await _sendJson(
      'POST',
      ApiConfig.registerEndpoint,
      body: {
        'email': email.trim(),
        'password': password,
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'location': location.trim(),
      },
      expectedStatus: 201,
    );
  }

  Future<AuthUser> fetchProfile() async {
    final data = await _sendJson('GET', ApiConfig.profileEndpoint, expectedStatus: 200);
    return _parseUser(data);
  }

  Future<AuthUser?> restoreProfile() async {
    await _loadCookies();
    if (!kIsWeb && !_cookies.containsKey('sessionid')) return null;
    return fetchProfile();
  }

  Future<AuthUser> updateProfile({
    required String email,
    required String firstName,
    required String lastName,
    required String location,
  }) async {
    final data = await _sendJson(
      'PATCH',
      ApiConfig.profileEndpoint,
      body: {
        'email': email.trim(),
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'location': location.trim(),
      },
      expectedStatus: 200,
    );
    return _parseUser(data);
  }

  Future<void> logout() async {
    try {
      await _sendJson('POST', ApiConfig.logoutEndpoint, expectedStatus: 200);
    } finally {
      await clearSession();
    }
  }

  Future<void> clearSession() async {
    final pending = _cookiesLoaded;
    if (pending != null) {
      await pending;
    }
    _cookiesLoaded = Future<void>.value();
    _cookies.clear();
    await _cookieStore.clear();
  }

  Future<Map<String, String>> sessionHeaders() async {
    await _loadCookies();
    final cookieHeader = _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');
    final csrfToken = _cookies['csrftoken'];
    return {if (!kIsWeb && cookieHeader.isNotEmpty) 'Cookie': cookieHeader, 'X-CSRFToken': ?csrfToken};
  }

  Future<http.Response> authenticatedGet(Uri uri) async {
    final headers = await sessionHeaders();
    try {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers.addAll({'Accept': 'application/json', ...headers});
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
      await _captureCookies(response);
      return response;
    } on TimeoutException {
      throw const AuthApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const AuthApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  Future<http.Response> authenticatedPostJson(Uri uri, {required Map<String, dynamic> body}) async {
    final headers = await sessionHeaders();
    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers.addAll({
          ...headers,
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          if (!kIsWeb) 'Referer': uri.toString(),
        })
        ..body = jsonEncode(body);
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      await _captureCookies(response);
      return response;
    } on TimeoutException {
      throw const AuthApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const AuthApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  Future<http.Response> authenticatedDelete(Uri uri) async {
    final headers = await sessionHeaders();
    try {
      final request = http.Request('DELETE', uri)
        ..followRedirects = false
        ..headers.addAll({...headers, 'Accept': 'application/json', if (!kIsWeb) 'Referer': uri.toString()});
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      await _captureCookies(response);
      return response;
    } on TimeoutException {
      throw const AuthApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const AuthApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  /// Mengirim form Django dengan sesi dan CSRF bersama, termasuk nilai berulang.
  Future<http.Response> authenticatedPostForm(Uri uri, Map<String, List<String>> fields) async {
    final headers = await sessionHeaders();
    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers.addAll({
          ...headers,
          'Accept': 'application/json',
          'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
          'X-Requested-With': 'XMLHttpRequest',
          if (!kIsWeb) 'Referer': uri.toString(),
        })
        ..body = fields.entries
            .expand(
              (entry) => entry.value.map(
                (value) => '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(value)}',
              ),
            )
            .join('&');
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
      await _captureCookies(response);
      return response;
    } on TimeoutException {
      throw const AuthApiException(
        'Koneksi terlalu lama. Muat ulang daftar untuk memeriksa hasil sebelum mencoba lagi.',
      );
    } on http.ClientException {
      throw const AuthApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  AuthUser _parseUser(dynamic data) {
    try {
      final response = data as Map<String, dynamic>;
      return AuthUser.fromJson(response['user'] as Map<String, dynamic>);
    } on TypeError {
      throw const AuthApiException('Format data akun dari server tidak sesuai.');
    } on FormatException {
      throw const AuthApiException('Format data akun dari server tidak sesuai.');
    }
  }

  Future<dynamic> _sendJson(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
    required int expectedStatus,
    bool isLogin = false,
  }) async {
    final headers = await sessionHeaders();
    try {
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll({
          ...headers,
          'Accept': 'application/json',
          if (body != null) 'Content-Type': 'application/json',
          if (!kIsWeb && method != 'GET') 'Referer': uri.toString(),
        });
      if (body != null) request.body = jsonEncode(body);

      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
      await _captureCookies(response);
      if (response.statusCode != expectedStatus) throw _responseError(response, isLogin: isLogin);
      try {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        await _captureCsrfToken(data);
        return data;
      } on FormatException {
        throw const AuthApiException('Server tidak mengirimkan data akun yang valid.');
      }
    } on AuthApiException {
      rethrow;
    } on TimeoutException {
      throw const AuthApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const AuthApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  AuthApiException _responseError(http.Response response, {bool isLogin = false}) {
    final status = response.statusCode;
    final fallback = switch (status) {
      401 =>
        isLogin ? 'Email atau password salah.' : 'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.',
      403 => 'Sesi tidak valid. Silakan masuk kembali.',
      404 => 'Layanan akun tidak ditemukan.',
      429 => 'Terlalu banyak percobaan. Coba lagi beberapa saat.',
      _ => 'Permintaan akun gagal. Coba lagi.',
    };

    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic>) {
        final errors = _fieldErrors(data['errors'] ?? data);
        final message = data['message']?.toString() ?? data['detail']?.toString();
        final safeMessage = message == 'Authentication credentials were not provided.'
            ? 'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.'
            : message;
        return AuthApiException(
          safeMessage ?? _firstError(errors) ?? fallback,
          statusCode: status,
          fieldErrors: errors,
        );
      }
    } on FormatException {
      // HTML error pages and redirects are not useful validation responses.
    }
    return AuthApiException(fallback, statusCode: status);
  }

  Map<String, List<String>> _fieldErrors(dynamic value) {
    if (value is! Map<String, dynamic>) return const {};
    final errors = <String, List<String>>{};
    for (final entry in value.entries) {
      if (entry.key == 'status' || entry.key == 'message' || entry.key == 'detail') continue;
      final values = entry.value is List ? entry.value as List : [entry.value];
      errors[entry.key] = values.map((item) => item.toString()).toList();
    }
    return errors;
  }

  String? _firstError(Map<String, List<String>> errors) {
    for (final messages in errors.values) {
      if (messages.isNotEmpty) return messages.first;
    }
    return null;
  }

  Future<void> _loadCookies() {
    return _cookiesLoaded ??= _readCookies();
  }

  Future<void> _readCookies() async {
    final saved = await _cookieStore.read();
    if (saved == null || saved.isEmpty) return;
    for (final pair in saved.split(';')) {
      final separator = pair.indexOf('=');
      if (separator <= 0) continue;
      _cookies[pair.substring(0, separator).trim()] = pair.substring(separator + 1).trim();
    }
  }

  Future<void> _captureCookies(http.Response response) async {
    await _loadCookies();
    final header = response.headers['set-cookie'];
    if (header == null) return;

    final cookies = header.split(RegExp(r",(?=\s*[!#$%&'*+\-.^_`|~0-9A-Za-z]+=)"));
    for (final cookie in cookies) {
      final segments = cookie.split(';');
      final pair = segments.first.trim();
      final separator = pair.indexOf('=');
      if (separator <= 0) continue;
      final name = pair.substring(0, separator).trim();
      final value = pair.substring(separator + 1).trim();
      var deleted = value.isEmpty || value == '""';
      if (!deleted) {
        for (final attr in segments.skip(1)) {
          final attrSep = attr.indexOf('=');
          if (attrSep <= 0) continue;
          final attrName = attr.substring(0, attrSep).trim().toLowerCase();
          final attrVal = attr.substring(attrSep + 1).trim();
          if (attrName == 'max-age') {
            final maxAge = int.tryParse(attrVal);
            if (maxAge != null && maxAge <= 0) {
              deleted = true;
              break;
            }
          } else if (attrName == 'expires' && attrVal.contains('1970')) {
            deleted = true;
            break;
          }
        }
      }
      if (deleted) {
        _cookies.remove(name);
      } else {
        _cookies[name] = value;
      }
    }
    if (_cookies.isEmpty) {
      await _cookieStore.clear();
    } else {
      final cookieHeader = _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');
      await _cookieStore.write(cookieHeader);
    }
  }

  Future<void> _captureCsrfToken(dynamic data) async {
    if (data is! Map<String, dynamic>) return;
    final token = data['csrf_token'];
    if (token is! String || token.isEmpty) return;
    _cookies['csrftoken'] = token;
    final cookieHeader = _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');
    await _cookieStore.write(cookieHeader);
  }
}
