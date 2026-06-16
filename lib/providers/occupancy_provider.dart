import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/occupancy_data.dart';
import '../services/arduino_cloud_service.dart';
import '../services/bluetooth_service.dart';
import '../services/notification_service.dart';

// =====================================================================
// WebSocket / WiFi service provider
// =====================================================================
final websocketServiceProvider = Provider<ArduinoCloudService>((ref) {
  final service = ArduinoCloudService();
  Future.microtask(() => service.connect());
  ref.onDispose(() => service.dispose());
  return service;
});

// =====================================================================
// Bluetooth service provider
// =====================================================================
final bluetoothServiceProvider = Provider<BleService>((ref) {
  final service = BleService.instance;
  ref.onDispose(() => service.disconnect());
  return service;
});

// =====================================================================
// Merged occupancy notifier
// =====================================================================

/// Holds the current [OccupancyData] from any transport.
/// Every update fires threshold push-notifications.
class OccupancyNotifier extends StateNotifier<OccupancyData> {
  OccupancyNotifier()
      : super(OccupancyData(
          currentCount: 0,
          maxCapacity: 100,
          flowRatePpm: 0,
          status: "OFFLINE",
        ));

  void _checkThresholds(OccupancyData data) {
    NotificationService.instance.checkAndNotify(
      currentCount: data.currentCount,
      maxCapacity:  data.maxCapacity,
      deviceName:   data.deviceName,
    );
  }

  void updateFromBluetooth(OccupancyData data) {
    state = data;
    _checkThresholds(data);
  }

  void updateFromWifi(OccupancyData data) {
    state = data;
    _checkThresholds(data);
  }

  void updateFromWebSocket(OccupancyData data) {
    state = data;
    _checkThresholds(data);
  }
}

/// Single source of truth for occupancy data.
final occupancyNotifierProvider =
    StateNotifierProvider<OccupancyNotifier, OccupancyData>((ref) {
  final notifier = OccupancyNotifier();

  // Wire WebSocket stream
  final wsService = ref.watch(websocketServiceProvider);
  wsService.dataStream.listen((data) => notifier.updateFromWebSocket(data));

  // Wire BLE stream — data from Bluetooth feeds the same notifier
  final bleService = ref.watch(bluetoothServiceProvider);
  bleService.dataStream.listen((data) => notifier.updateFromBluetooth(data));

  return notifier;
});

// =====================================================================
// Legacy StreamProvider (backwards compat)
// =====================================================================
final occupancyProvider = StreamProvider<OccupancyData>((ref) {
  final service = ref.watch(websocketServiceProvider);
  service.dataStream.listen((data) {
    NotificationService.instance.checkAndNotify(
      currentCount: data.currentCount,
      maxCapacity:  data.maxCapacity,
      deviceName:   data.deviceName,
    );
  });
  return service.dataStream;
});
