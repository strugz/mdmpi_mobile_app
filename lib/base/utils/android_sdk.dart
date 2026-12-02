import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';

/// The phone's Android API level, read from MainActivity's `mdmpi/sim_info`
/// channel (no permission needed).
class BAndroidSdk {
  BAndroidSdk._();

  static const _channel = MethodChannel('mdmpi/sim_info');

  /// The last API level that needs the SMS build (Android 11).
  static const lastSmsBuildSdk = 30;

  /// Null off Android or when it cannot be read.
  static Future<int?> version() async {
    if (!GetPlatform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<int>('sdkInt');
    } catch (e) {
      logDebug('BAndroidSdk: not read: $e');
      return null;
    }
  }

  static const _names = {
    21: '5',
    22: '5.1',
    23: '6',
    24: '7',
    25: '7.1',
    26: '8',
    27: '8.1',
    28: '9',
    29: '10',
    30: '11',
    31: '12',
    32: '12L',
    33: '13',
    34: '14',
    35: '15',
    36: '16',
  };

  /// "Android 10" for 29; "Android (API 40)" for levels not listed.
  static String label(int sdk) =>
      _names[sdk] == null ? 'Android (API $sdk)' : 'Android ${_names[sdk]}';
}
