import 'package:flutter/services.dart';

/// Thin Android platform bridge reporting real charging state when available.
///
/// Returns `null` on unsupported platforms or test environments so UI never
/// invents or assumes charging status.
class DeviceBattery {
  DeviceBattery._();

  static const _channel = MethodChannel('com.chessdna.chess_dna/device');

  static Future<bool?> isCharging() async {
    try {
      final result = await _channel.invokeMethod<bool>('isCharging');
      return result;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
