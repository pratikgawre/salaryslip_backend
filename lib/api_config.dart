import 'package:flutter/foundation.dart';

class ApiConfig {
  static const _hostOverride = String.fromEnvironment('API_HOST');

  static const _port = String.fromEnvironment('API_PORT', defaultValue: '3000');

  static String get baseUrl {
    if (_hostOverride.isNotEmpty) {
      if (_hostOverride.startsWith('http://') ||
          _hostOverride.startsWith('https://')) {
        return _hostOverride;
      }

      return 'http://$_hostOverride:$_port';
    }

    /*
    |--------------------------------------------------------------------------
    | Android Emulator
    |--------------------------------------------------------------------------
    */

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$_port';
    }

    /*
    |--------------------------------------------------------------------------
    | Windows Desktop / Web
    |--------------------------------------------------------------------------
    */

    return 'http://127.0.0.1:$_port';
  }

  static String get payslipsUrl => '$baseUrl/api/payslips';
}
