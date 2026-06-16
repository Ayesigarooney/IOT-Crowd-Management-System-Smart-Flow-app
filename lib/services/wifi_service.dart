import 'package:permission_handler/permission_handler.dart';
import 'package:wifi_iot/wifi_iot.dart';

class WifiService {
  /// =========================
  /// CHECK WIFI STATUS
  /// =========================
  Future<bool> isWifiEnabled() async {
    try {
      return await WiFiForIoTPlugin.isEnabled() ?? false;
    } catch (e) {
      return false;
    }
  }

  /// =========================
  /// REQUEST PERMISSIONS
  /// =========================
  Future<bool> requestPermissions() async {
    final location = await Permission.locationWhenInUse.request();
    final wifi = await Permission.nearbyWifiDevices.request();

    return location.isGranted && wifi.isGranted;
  }

  /// =========================
  /// SCAN WIFI NETWORKS
  /// =========================
  Future<List<WifiNetwork>> scanNetworks() async {
    try {
      final enabled = await isWifiEnabled();
      if (!enabled) return [];

      final permissionOk = await requestPermissions();
      if (!permissionOk) return [];

      await WiFiForIoTPlugin.forceWifiUsage(true);

      final list = await WiFiForIoTPlugin.loadWifiList();
      if (list == null) return [];

      // ================= CLEAN DATA =================
      final filtered = list.where((n) {
        final ssid = n.ssid;
        return ssid != null &&
            ssid.isNotEmpty &&
            ssid != "<unknown ssid>";
      }).toList();

      // REMOVE DUPLICATES
      final Map<String, WifiNetwork> unique = {};
      for (var net in filtered) {
        if (net.ssid != null) {
          unique[net.ssid!] = net;
        }
      }

      return unique.values.toList();
    } catch (e) {
      return [];
    }
  }

  /// =========================
  /// FIND ESP32 DEVICE AUTOMATICALLY
  /// =========================
  WifiNetwork? findEsp32Device(List<WifiNetwork> networks) {
    try {
      for (var net in networks) {
        final ssid = net.ssid?.toLowerCase() ?? "";

        // Common ESP32 patterns
        if (ssid.contains("esp32") ||
            ssid.contains("crowdflow") ||
            ssid.contains("iot") ||
            ssid.contains("arduino")) {
          return net;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// =========================
  /// AUTO CONNECT TO ESP32 HOTSPOT
  /// =========================
  Future<bool> connectToEsp32(String ssid, {String? password}) async {
    try {
      return await WiFiForIoTPlugin.connect(
        ssid,
        password: password ?? "",
        security: NetworkSecurity.WPA,
        joinOnce: true,
        withInternet: false,
      );
    } catch (e) {
      return false;
    }
  }

  /// =========================
  /// DISCONNECT WIFI (OPTIONAL)
  /// =========================
  Future<bool> disconnect() async {
    try {
      return await WiFiForIoTPlugin.disconnect();
    } catch (e) {
      return false;
    }
  }

  /// =========================
  /// SIGNAL QUALITY HELPER
  /// =========================
  int getSignalStrength(int level) {
    if (level >= -50) return 100;
    if (level >= -60) return 80;
    if (level >= -70) return 60;
    if (level >= -80) return 40;
    return 20;
  }
}