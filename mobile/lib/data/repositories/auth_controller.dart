import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../domain/models/farm_models.dart';
import '../services/api_client.dart';
import '../services/secure_token_storage.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    required ApiClient apiClient,
    required SecureTokenStorage tokenStorage,
  })  : _api = apiClient,
        _storage = tokenStorage;

  final ApiClient _api;
  final SecureTokenStorage _storage;

  UserSession? _user;
  UserSession? get user => _user;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String _localeCode = 'en';
  String get localeCode => _localeCode;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      final savedLocale = await _storage.getLocale();
      if (savedLocale != null && savedLocale.isNotEmpty) {
        _localeCode = savedLocale;
      }
      final token = await _storage.getAccessToken();
      final userJson = await _storage.getUserJson();
      if (token != null && token.isNotEmpty && userJson != null) {
        _user = UserSession.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
        try {
          final fresh = await _api.get('/auth/me') as Map<String, dynamic>;
          _user = UserSession.fromJson(fresh);
          await _storage.saveSession(
            accessToken: token,
            refreshToken: await _storage.getRefreshToken() ?? '',
            userJson: jsonEncode(_user!.toJson()),
          );
        } catch (_) {
          // Offline mode: keep cached user session.
        }
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setLocale(String code) async {
    _localeCode = code;
    await _storage.saveLocale(code);
    notifyListeners();
  }

  Future<void> requestOtp(String phone) async {
    await _api.post('/auth/otp/request', body: {'phone': phone}, withAuth: false);
  }

  Future<void> verifyOtp({
    required String phone,
    required String otp,
    String? name,
  }) async {
    final resp = await _api.post(
      '/auth/otp/verify',
      body: {'phone': phone, 'otp': otp, if (name != null && name.isNotEmpty) 'name': name},
      withAuth: false,
    ) as Map<String, dynamic>;

    final userMap = resp['user'] as Map<String, dynamic>;
    _user = UserSession.fromJson(userMap);
    await _storage.saveSession(
      accessToken: resp['access_token'] as String,
      refreshToken: (resp['refresh_token'] as String?) ?? '',
      userJson: jsonEncode(_user!.toJson()),
    );
    notifyListeners();
  }

  Future<void> markProfileComplete() async {
    if (_user == null) return;
    _user = UserSession(
      id: _user!.id,
      phone: _user!.phone,
      name: _user!.name,
      role: _user!.role,
      isProfileComplete: true,
    );
    final token = await _storage.getAccessToken() ?? '';
    final refresh = await _storage.getRefreshToken() ?? '';
    await _storage.saveSession(
      accessToken: token,
      refreshToken: refresh,
      userJson: jsonEncode(_user!.toJson()),
    );
    notifyListeners();
  }

  Future<void> logout() async {
    _user = null;
    await _storage.clearAll();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await _api.delete('/auth/account');
    await logout();
  }
}
