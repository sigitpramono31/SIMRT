import 'package:flutter/foundation.dart';

class AppConfig {
  static const String prefServerUrl = 'simrt_server_url';
  static const String prefUserJson = 'simrt_user_json';

  static String get defaultBaseUrl {
    if (kIsWeb) {
      return 'http://localhost:8080/SIMRT/api';
    }
    // Alamat default server SIMRT di jaringan lokal
    return 'http://192.168.225.204:8080/SIMRT/api';
  }

  static String normalizeBaseUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return defaultBaseUrl;
    if (trimmed.endsWith('/api')) return trimmed;
    return '$trimmed/api';
  }
}
