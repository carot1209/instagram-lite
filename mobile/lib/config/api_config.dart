import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _storageKey = 'ig_lite_server_url';
  static const _storage = FlutterSecureStorage();

  static String? _customBaseUrl;

  static Future<void> init() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _customBaseUrl = _normalize(saved);
      }
    } catch (_) {
      // Ignore storage read errors on first boot
    }
  }

  static Future<void> setBaseUrl(String url) async {
    final cleaned = _normalize(url);
    if (cleaned.isEmpty) {
      _customBaseUrl = null;
      await _storage.delete(key: _storageKey);
    } else {
      _customBaseUrl = cleaned;
      await _storage.write(key: _storageKey, value: cleaned);
    }
  }

  static String _normalize(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static String get baseUrl {
    if (_customBaseUrl != null && _customBaseUrl!.isNotEmpty) {
      return _customBaseUrl!;
    }
    if (_envBaseUrl.isNotEmpty) return _normalize(_envBaseUrl);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Android Emulator maps host localhost to 10.0.2.2
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static String get wsBaseUrl {
    final httpUrl = baseUrl;
    if (httpUrl.startsWith('https://')) {
      return httpUrl.replaceFirst('https://', 'wss://');
    }
    return httpUrl.replaceFirst('http://', 'ws://');
  }

  static String resolveMediaUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '$baseUrl$url';
  }
}
