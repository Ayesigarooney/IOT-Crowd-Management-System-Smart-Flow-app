import 'dart:io';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// =========================
  /// STORAGE (PDF / CSV EXPORT)
  /// =========================
  static Future<bool> requestStoragePermission() async {
    if (Platform.isAndroid) {
      // Android 13+ uses granular media permissions
      final storage = await Permission.storage.request();
      if (storage.isGranted) return true;
      // For API 33+ try media permissions
      final results = await [
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ].request();
      return results.values.every((s) => s.isGranted || s.isLimited);
    }
    return true;
  }

  /// =========================
  /// LOCATION (WIFI SCAN NEEDS THIS)
  /// =========================
  static Future<bool> requestLocationPermission() async {
    final status = await Permission.locationWhenInUse.request();
    return status.isGranted;
  }

  /// =========================
  /// BLUETOOTH PERMISSIONS (ESP32 BT MODE)
  /// =========================
  static Future<bool> requestBluetoothPermissions() async {
    // Request permissions sequentially to avoid conflicts
    final scan = await Permission.bluetoothScan.request();
    await Future.delayed(const Duration(milliseconds: 100));
    final connect = await Permission.bluetoothConnect.request();
    return scan.isGranted && connect.isGranted;
  }

  /// =========================
  /// NOTIFICATIONS (ALERT SYSTEM)
  /// =========================
  static Future<bool> requestNotificationPermission() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }

  /// =========================
  /// REQUEST ALL (APP START)
  /// =========================
  static Future<bool> requestAll() async {
    // Request permissions sequentially to avoid Android's concurrent request limitation
    try {
      await requestLocationPermission();
      await Future.delayed(const Duration(milliseconds: 200));
      
      await requestBluetoothPermissions();
      await Future.delayed(const Duration(milliseconds: 200));
      
      await requestNotificationPermission();
      
      return true;
    } catch (e) {
      print('Permission request error: $e');
      return false;
    }
  }

  /// =========================
  /// CHECK STATUS (DEBUG)
  /// =========================
  static Future<Map<String, bool>> checkStatus() async {
    return {
      "location": await Permission.locationWhenInUse.isGranted,
      "bluetooth_scan": await Permission.bluetoothScan.isGranted,
      "bluetooth_connect": await Permission.bluetoothConnect.isGranted,
      "notification": await Permission.notification.isGranted,
      "storage": await Permission.storage.isGranted,
    };
  }

  /// =========================
  /// OPEN SETTINGS IF DENIED
  /// =========================
  static Future<void> openSettings() async {
    await openAppSettings();
  }
}