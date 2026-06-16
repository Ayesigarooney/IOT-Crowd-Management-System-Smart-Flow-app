import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/arduino_cloud_service.dart';

// ── WebSocket service (singleton for the app's lifetime) ───────────────────
final websocketServiceProvider = Provider<ArduinoCloudService>((ref) {
  final service = ArduinoCloudService();
  Future.microtask(() => service.connect());
  ref.onDispose(() => service.dispose());
  return service;
});

// ── Connection status — driven by the real WebSocket stream ───────────────
/// True only when the WebSocket is up AND at least one real data packet
/// has been received from the ESP32 (mirrors ArduinoCloudService.isConnected).
final connectionStatusProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(websocketServiceProvider);
  return service.connectionStream;
});

// ── WiFi RSSI ─────────────────────────────────────────────────────────────
final wifiRssiProvider = StateProvider<int?>((ref) => null);
