import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/config_storage.dart';
import '../models/user.dart';

class AuthProvider extends ChangeNotifier {
  final ConfigStorage _storage = ConfigStorage();
  late final ApiClient apiClient;

  String _backendUrl = ConfigStorage.defaultBackendUrl;
  AppUser? _user;
  bool _isInitialized = false;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider() {
    apiClient = ApiClient(baseUrl: _backendUrl);
  }

  String get backendUrl => _backendUrl;
  AppUser? get user => _user;
  bool get isAuthenticated => _user != null && apiClient.token != null;
  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get _deviceName {
    if (kIsWeb) return 'web-client';
    if (Platform.isAndroid) return 'android-app';
    if (Platform.isWindows) return 'windows-app';
    return 'flutter-app';
  }

  Future<void> initialize() async {
    _backendUrl = await _storage.getBackendUrl();
    apiClient.baseUrl = _backendUrl;

    final savedToken = await _storage.getToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      apiClient.token = savedToken;
      try {
        _user = await apiClient.me();
      } on ApiException catch (e) {
        if (e.statusCode == 401) {
          await _storage.clearToken();
          apiClient.token = null;
          _user = null;
        }
      } catch (_) {
        // Jika backend sedang offline, biarkan user bisa mengganti URL / login ulang.
      }
    }

    _isInitialized = true;
    notifyListeners();
  }

  Future<bool> updateBackendUrl(String newUrl) async {
    final normalized = ConfigStorage.normalizeUrl(newUrl);
    if (normalized.isEmpty ||
        (!normalized.startsWith('http://') && !normalized.startsWith('https://'))) {
      _errorMessage = 'URL harus diawali http:// atau https://';
      notifyListeners();
      return false;
    }

    _backendUrl = normalized;
    apiClient.baseUrl = normalized;
    await _storage.setBackendUrl(normalized);
    _errorMessage = null;
    notifyListeners();
    return true;
  }

  Future<bool> testConnection(String url) async {
    final tempClient = ApiClient(baseUrl: ConfigStorage.normalizeUrl(url));
    return tempClient.checkHealth();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await apiClient.login(
        email: email.trim(),
        password: password,
        deviceName: _deviceName,
      );
      apiClient.token = result.token;
      await _storage.setToken(result.token);
      _user = result.user;
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await apiClient.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
        passwordConfirmation: passwordConfirmation,
        deviceName: _deviceName,
      );
      apiClient.token = result.token;
      await _storage.setToken(result.token);
      _user = result.user;
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await apiClient.logout();
    await _storage.clearToken();
    apiClient.token = null;
    _user = null;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
