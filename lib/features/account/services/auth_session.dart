import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/network/authenticated_session.dart';
import 'package:wearback_mobile/features/account/models/auth_user.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';

class AuthSessionController extends ChangeNotifier implements AuthenticatedSession {
  final AuthApiClient api;
  AuthUser? _user;
  bool _isLoading = false;
  bool _isBusy = false;
  bool _initialized = false;
  String? _restoreError;

  AuthSessionController({AuthApiClient? api}) : api = api ?? AuthApiClient();

  AuthUser? get user => _user;
  bool get isLoading => _isLoading;
  bool get isBusy => _isBusy;
  bool get initialized => _initialized;
  String? get restoreError => _restoreError;
  @override
  bool get isAuthenticated => _user != null;

  Future<void> restore() async {
    if ((_initialized && _restoreError == null) || _isLoading) return;
    _isLoading = true;
    _restoreError = null;
    notifyListeners();
    try {
      _user = await api.restoreProfile();
      _initialized = true;
    } on AuthApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await api.clearSession();
        _user = null;
        _initialized = true;
      } else {
        _restoreError = error.message;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> login({required String email, required String password}) async {
    await _runBusy(() async {
      _user = await api.login(email: email, password: password);
      _restoreError = null;
      _initialized = true;
    });
  }

  Future<void> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String location,
  }) async {
    await _runBusy(() async {
      await api.register(
        email: email,
        password: password,
        firstName: firstName,
        lastName: lastName,
        location: location,
      );
      try {
        _user = await api.login(email: email, password: password);
        _restoreError = null;
        _initialized = true;
      } on AuthApiException {
        throw const AuthApiException('Akun berhasil dibuat, tetapi belum dapat masuk. Silakan masuk kembali.');
      }
    });
  }

  Future<void> updateProfile({
    required String email,
    required String firstName,
    required String lastName,
    required String location,
  }) async {
    await _runBusy(() async {
      try {
        _user = await api.updateProfile(email: email, firstName: firstName, lastName: lastName, location: location);
      } on AuthApiException catch (error) {
        if (error.statusCode == 401 || error.statusCode == 403) {
          await expireSession();
          throw const AuthApiException('Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.');
        }
        rethrow;
      }
    });
  }

  Future<void> expireSession() async {
    await api.clearSession();
    _user = null;
    _restoreError = null;
    _initialized = true;
    notifyListeners();
  }

  Future<void> logout() async {
    await _runBusy(() async {
      try {
        await api.logout();
      } finally {
        _user = null;
        _restoreError = null;
      }
    });
  }

  Future<Map<String, String>> sessionHeaders() => api.sessionHeaders();

  @override
  Future<http.Response> get(Uri uri) async {
    try {
      return await api.authenticatedGet(uri);
    } on AuthApiException catch (error) {
      throw AuthenticatedRequestException(error.message, statusCode: error.statusCode);
    }
  }

  @override
  Future<http.Response> postJson(Uri uri, {required Map<String, dynamic> body}) async {
    try {
      return await api.authenticatedPostJson(uri, body: body);
    } on AuthApiException catch (error) {
      throw AuthenticatedRequestException(error.message, statusCode: error.statusCode);
    }
  }

  @override
  Future<http.Response> delete(Uri uri) async {
    try {
      return await api.authenticatedDelete(uri);
    } on AuthApiException catch (error) {
      throw AuthenticatedRequestException(error.message, statusCode: error.statusCode);
    }
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    _isBusy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }
}
