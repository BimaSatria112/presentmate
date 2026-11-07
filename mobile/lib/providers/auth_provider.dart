import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/app_user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._api, this._tokens) {
    _api.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient _api;
  final TokenStorage _tokens;

  AuthStatus status = AuthStatus.unknown;
  AppUser? user;

  Future<void> init() async {
    final token = await _tokens.read();
    if (token == null) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    try {
      final res = await _api.request('GET', '/auth/me');
      user = AppUser.fromJson(res['data']['user'] as Map<String, dynamic>);
      status = AuthStatus.authenticated;
    } on ApiException catch (e) {
      if (e.statusCode == 401) await _tokens.clear();
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<void> register(String name, String email, String password) =>
      _authenticate('/auth/register', {'name': name, 'email': email, 'password': password});

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    final res = await _api.request('POST', path, data: body);
    final data = res['data'] as Map<String, dynamic>;
    await _tokens.save(data['token'] as String);
    user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    status = AuthStatus.authenticated;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await _api.request('POST', '/auth/logout');
    } on ApiException {
      // Tetap keluar di sisi aplikasi walaupun server tidak terjangkau.
    }
    await _clearSession();
  }

  Future<void> _handleUnauthorized() => _clearSession();

  Future<void> _clearSession() async {
    await _tokens.clear();
    user = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}