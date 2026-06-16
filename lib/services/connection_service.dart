import 'package:shared_preferences/shared_preferences.dart';

class ConnectionService {
  static const String _ipKey          = 'esp32_ip';
  static const String _maxCapacityKey = 'max_capacity';

  // ── IP ─────────────────────────────────────────────────────────
  /// Returns the last saved ESP32 IP.
  /// Defaults to 192.168.4.1 — the ESP32 SoftAP gateway address —
  /// so the app works immediately after first WiFi connect without
  /// requiring any manual IP entry.
  Future<String> getSavedIp() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ipKey) ?? '192.168.4.1';
  }

  Future<void> saveIp(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ipKey, ip.trim());
  }

  // ── MAX CAPACITY ───────────────────────────────────────────────
  Future<int> getSavedMaxCapacity() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_maxCapacityKey) ?? 50;
  }

  Future<void> saveMaxCapacity(int capacity) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_maxCapacityKey, capacity);
  }
}
