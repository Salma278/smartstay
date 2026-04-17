import 'package:flutter/foundation.dart';

class AppSetting {
  static const String appName = 'SmartStay';

  static const String _apiPath = '/api';
  static const String _androidEmulatorHost = 'http://10.0.2.2:1337';
  static const String _localHost = 'http://127.0.0.1:1337';

  static const List<String> propertyCategories = [
    'All',
    'Studio',
    'Apartment',
    'Room',
    'Shared',
  ];

  static String get baseUrl {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredUrl.isNotEmpty) {
      return _normalizeBaseUrl(configuredUrl);
    }

    if (kIsWeb) {
      return 'http://localhost:1337';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _androidEmulatorHost;
      default:
        return _localHost;
    }
  }

  static String apiUrl(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '${_normalizeBaseUrl(baseUrl)}$_apiPath$normalizedPath';
  }

  static String _normalizeBaseUrl(String url) {
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }
}
