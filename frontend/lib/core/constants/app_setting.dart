import 'package:flutter/foundation.dart';

class AppSetting {
  static const String appName = 'SmartStay';

  static const String _apiPath = '/api';
  static const String _androidEmulatorHost = 'http://10.0.2.2:1337';
  static const String _androidPhysicalHost = String.fromEnvironment(
    'ANDROID_PHYSICAL_API_BASE_URL',
    defaultValue: 'http://172.20.10.4:1337',
  );
  static const String _defaultHost = 'http://localhost:1337';
  static const bool _useAndroidEmulator = bool.fromEnvironment(
    'USE_ANDROID_EMULATOR',
    defaultValue: false,
  );

  static const List<String> propertyCategories = [
    'All',
    'Studio',
    'Apartment',
    'Room',
    'Shared',
  ];

  static String get baseUrl {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (_isUsableBaseUrl(configuredUrl)) {
      return _normalizeBaseUrl(configuredUrl);
    }

    if (kIsWeb) {
      return _defaultHost;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final androidTarget = _useAndroidEmulator
            ? _androidEmulatorHost
            : _androidPhysicalHost;
        return _isUsableBaseUrl(androidTarget) ? androidTarget : _defaultHost;
      default:
        return _defaultHost;
    }
  }

  static String apiUrl(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '${_normalizeBaseUrl(baseUrl)}$_apiPath$normalizedPath';
  }

  static String _normalizeBaseUrl(String url) {
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  static bool _isUsableBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;

    final lower = trimmed.toLowerCase();
    if (lower.contains('ton_ip_pc') || lower.contains('<') || lower.contains('>')) {
      return false;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    if (!(uri.scheme == 'http' || uri.scheme == 'https')) return false;
    if (uri.host.trim().isEmpty) return false;
    return true;
  }
}
