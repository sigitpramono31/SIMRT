import 'package:flutter/foundation.dart';

class AppConfig {
  static const String prefServerUrl = 'simrt_server_url';
  static const String prefUserJson = 'simrt_user_json';

  static String get defaultBaseUrl {
    if (kIsWeb) {
      return 'http://localhost:8080/SIMRT/api';
    }
    // 10.0.2.2 mengarah ke localhost komputer host dari Android Emulator
    return 'http://10.0.2.2:8080/SIMRT/api';
  }

  static String normalizeBaseUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return defaultBaseUrl;
    if (trimmed.endsWith('/api')) return trimmed;
    return '$trimmed/api';
  }
}
