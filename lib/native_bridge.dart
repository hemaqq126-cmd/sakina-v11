import 'package:flutter/services.dart';

/// Bridge to the Android side: location, exact alarms and adhan playback.
/// Every call is guarded, so the app still runs (without adhan) when the
/// platform side is missing, e.g. in tests.
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('sakina/native');

  /// Returns "lat,lng" for the device, or null when location is unavailable
  /// or permission was refused.
  static Future<String?> locate() async {
    try {
      final r = await _ch.invokeMethod<String>('locate');
      return r;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> exactAlarmGranted() async {
    try {
      return await _ch.invokeMethod<bool>('exactAlarmGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openExactAlarmSettings() async {
    try {
      await _ch.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> requestNotificationPermission() async {
    try {
      await _ch.invokeMethod<void>('requestNotification');
    } catch (_) {}
  }

  /// Schedules the adhan. [millis] are epoch milliseconds, [labels] the prayer
  /// names, index for index.
  static Future<void> scheduleAdhan(List<int> millis, List<String> labels) async {
    try {
      await _ch.invokeMethod<void>('scheduleAdhan', <String, dynamic>{
        'at': millis,
        'labels': labels,
      });
    } catch (_) {}
  }

  static Future<void> cancelAdhan() async {
    try {
      await _ch.invokeMethod<void>('cancelAdhan');
    } catch (_) {}
  }

  static Future<void> playAdhanNow() async {
    try {
      await _ch.invokeMethod<void>('playAdhanNow');
    } catch (_) {}
  }

  static Future<void> stopAdhan() async {
    try {
      await _ch.invokeMethod<void>('stopAdhan');
    } catch (_) {}
  }
}
