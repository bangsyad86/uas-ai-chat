import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan URL backend (non-sensitif) dan token Sanctum (sensitif).
class ConfigStorage {
  static const String _backendUrlKey = 'backend_url';
  static const String _tokenKey = 'sanctum_token';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  /// Default URL backend yang praktis untuk pengujian lokal:
  /// - Android Emulator: http://10.0.2.2:8000
  /// - Windows / platform lain: http://127.0.0.1:8000
  static String get defaultBackendUrl {
    if (!kIsWeb && Platform.isAndroid) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  Future<String> getBackendUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_backendUrlKey)?.trim();
    if (saved == null || saved.isEmpty) {
      return defaultBackendUrl;
    }
    return normalizeUrl(saved);
  }

  Future<void> setBackendUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_backendUrlKey, normalizeUrl(url));
  }

  Future<String?> getToken() async {
    try {
      return await _secureStorage.read(key: _tokenKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> setToken(String token) async {
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    await _secureStorage.delete(key: _tokenKey);
  }

  static String normalizeUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
