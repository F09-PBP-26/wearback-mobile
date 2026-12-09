import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/network/authenticated_session.dart';
import 'package:wearback_mobile/features/account/models/auth_user.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';

class AuthSessionController extends ChangeNotifier implements AuthenticatedSession {
  final AuthApiClient api;
  AuthUser? _user;
  bool _isLoading = false;
  int _busyCount = 0;
  int _authEpoch = 0;
  bool _initialized = false;
  bool _disposed = false;
  String? _restoreError;

  AuthSessionController({AuthApiClient? api}) : api = api ?? AuthApiClient();

  AuthUser? get user => _user;
  bool get isLoading => _isLoading;
  bool get isBusy => _busyCount > 0;
  bool get initialized => _initialized;
  String? get restoreError => _restoreError;
  @override
  bool get isAuthenticated => _user != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> restore() async {
    if ((_initialized && _restoreError == null) || _isLoading) return;
    final epoch = _authEpoch;
    _isLoading = true;
    _restoreError = null;
    _notify();
    try {
      final restored = await api.restoreProfile();
      if (epoch != _authEpoch) return;
      _user = restored;
      _initialized = true;
    } on AuthApiException catch (error) {
      if (epoch != _authEpoch) return;
      if (error.isAuthError) {
        await api.clearSession();
        if (epoch != _authEpoch) return;
        _user = null;
        _initialized = true;
      } else {
        _restoreError = error.message;
      }
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> login({required String email, required String password}) async {
    await _runBusy(() async {
      _authEpoch++;
      try {
        _user = await api.login(email: email, password: password);
        _restoreError = null;
        _initialized = true;
      } catch (_) {
        _user = null;
        rethrow;
      }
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
      _authEpoch++;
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
        _user = null;
        throw const AuthApiException('Akun berhasil dibuat, tetapi belum dapat masuk. Silakan masuk kembali.');
      } catch (_) {
        _user = null;
        rethrow;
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
        if (error.isAuthError) {
          await expireSession();
          throw const AuthApiException('Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.');
        }
        rethrow;
      }
    });
  }

  Future<void> expireSession() async {
    _authEpoch++;
    await api.clearSession();
    _user = null;
    _restoreError = null;
    _initialized = true;
    _notify();
  }

  Future<void> logout() async {
    await _runBusy(() async {
      _authEpoch++;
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
    _busyCount++;
    _notify();
    try {
      await action();
    } finally {
      _busyCount--;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    api.close();
    super.dispose();
  }
}
