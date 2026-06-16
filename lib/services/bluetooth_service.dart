import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' hide BluetoothService;
import 'package:permission_handler/permission_handler.dart';
import '../models/occupancy_data.dart';

/// UUIDs must match the ESP32 firmware exactly.
class BleUuids {
  static const service    = "12345678-1234-1234-1234-1234567890ab";
  static const stateChar  = "abcd1234-5678-1234-5678-abcdef123456"; // NOTIFY+READ
  static const cmdChar    = "abcd1234-5678-1234-5678-abcdef123457"; // WRITE
}

/// Singleton BLE service that mirrors ArduinoCloudService behaviour:
///   • Streams [OccupancyData] via [dataStream]
///   • Streams connection state via [connectionStream]
///   • Sends JSON commands via [sendCommand]
///   • Auto-reconnects on disconnect
class BleService {
  BleService._();
  static final BleService instance = BleService._();

  // ── Streams ───────────────────────────────────────────────────────────────
  final _dataCtrl       = StreamController<OccupancyData>.broadcast();
  final _connCtrl       = StreamController<bool>.broadcast();
  final _statusCtrl     = StreamController<String>.broadcast();

  Stream<OccupancyData> get dataStream       => _dataCtrl.stream;
  Stream<bool>          get connectionStream => _connCtrl.stream;
  /// Human-readable status messages for the UI.
  Stream<String>        get statusStream     => _statusCtrl.stream;

  // ── State ─────────────────────────────────────────────────────────────────
  bool              _connected       = false;
  bool              _disposed        = false;
  BluetoothDevice?  _device;
  BluetoothCharacteristic? _cmdChar;
  StreamSubscription? _notifySub;
  StreamSubscription? _connStateSub;
  Timer?            _reconnectTimer;
  int               _reconnectCount  = 0;

  bool get isConnected => _connected;
  BluetoothDevice? get connectedDevice => _device;

  // ── Permissions ───────────────────────────────────────────────────────────
  static Future<bool> requestPermissions() async {
    final results = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    return results.values.every((s) => s.isGranted || s.isLimited);
  }

  // ── Connect ───────────────────────────────────────────────────────────────
  Future<bool> connectTo(BluetoothDevice device) async {
    if (_disposed) return false;

    await _cleanup();
    _device = device;
    _reconnectCount = 0;

    return await _doConnect();
  }

  Future<bool> _doConnect() async {
    if (_device == null || _disposed) return false;

    _emitStatus('Connecting to ${_device!.platformName}…');

    try {
      await _device!.connect(
        timeout: const Duration(seconds: 12),
        autoConnect: false,
      );
    } catch (e) {
      _emitStatus('Connect failed: $e');
      _scheduleReconnect();
      return false;
    }

    // Watch for disconnection events from the OS
    _connStateSub = _device!.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _setConnected(false);
        _emitStatus('Disconnected — reconnecting…');
        _scheduleReconnect();
      }
    });

    // Discover services and wire up characteristics
    try {
      final services = await _device!.discoverServices();
      final svc = services.firstWhere(
        (s) => s.serviceUuid.toString().toLowerCase() ==
            BleUuids.service.toLowerCase(),
        orElse: () => throw Exception('SmartFlow service not found'),
      );

      // ── State characteristic (NOTIFY) ─────────────────────────────────
      final stateChar = svc.characteristics.firstWhere(
        (c) => c.characteristicUuid.toString().toLowerCase() ==
            BleUuids.stateChar.toLowerCase(),
        orElse: () => throw Exception('State characteristic not found'),
      );

      await stateChar.setNotifyValue(true);
      _notifySub = stateChar.onValueReceived.listen(_handleData);

      // Read initial snapshot immediately
      final initial = await stateChar.read();
      _handleData(initial);

      // ── Command characteristic (WRITE) ────────────────────────────────
      _cmdChar = svc.characteristics.firstWhere(
        (c) => c.characteristicUuid.toString().toLowerCase() ==
            BleUuids.cmdChar.toLowerCase(),
        orElse: () => throw Exception('Command characteristic not found'),
      );

      _setConnected(true);
      _reconnectCount = 0;
      _emitStatus('Connected to ${_device!.platformName}');
      return true;
    } catch (e) {
      _emitStatus('Setup failed: $e');
      await _device?.disconnect();
      _setConnected(false);
      _scheduleReconnect();
      return false;
    }
  }

  // ── Data handler ──────────────────────────────────────────────────────────
  void _handleData(List<int> bytes) {
    if (bytes.isEmpty) return;
    try {
      final raw = utf8.decode(bytes).trim();
      if (raw.isEmpty) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      // Skip pure alert packets
      if (json.containsKey('type') && json['type'] == 'alert') return;
      final data = OccupancyData.fromJson(json);
      if (!_dataCtrl.isClosed) _dataCtrl.add(data);
    } catch (e) {
      debugPrint('[BLE] Parse error: $e');
    }
  }

  // ── Send command ──────────────────────────────────────────────────────────
  /// Sends a JSON command to the ESP32 command characteristic.
  /// Identical API to [ArduinoCloudService.sendCommand].
  Future<bool> sendCommand(Map<String, dynamic> command) async {
    if (_cmdChar == null || !_connected) {
      debugPrint('[BLE] Cannot send — not connected');
      return false;
    }
    try {
      final bytes = utf8.encode(jsonEncode(command));
      // Use writeWithoutResponse for speed; fall back to write if needed
      await _cmdChar!.write(bytes, withoutResponse: true);
      debugPrint('[BLE] Sent: ${jsonEncode(command)}');
      return true;
    } catch (e) {
      debugPrint('[BLE] Send error: $e');
      return false;
    }
  }

  // ── Disconnect ────────────────────────────────────────────────────────────
  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    await _cleanup();
    _device = null;
  }

  // ── Reconnect with back-off ───────────────────────────────────────────────
  void _scheduleReconnect() {
    if (_disposed || _device == null) return;
    _reconnectTimer?.cancel();

    final delays = [3, 5, 8, 13, 21, 30];
    final secs   = delays[_reconnectCount.clamp(0, delays.length - 1)];
    _reconnectCount++;

    _emitStatus('Reconnecting in ${secs}s…');
    _reconnectTimer = Timer(Duration(seconds: secs), () {
      if (!_disposed && !_connected && _device != null) _doConnect();
    });
  }

  // ── Internal helpers ──────────────────────────────────────────────────────
  void _setConnected(bool v) {
    _connected = v;
    if (!_connCtrl.isClosed) _connCtrl.add(v);
  }

  void _emitStatus(String msg) {
    debugPrint('[BLE] $msg');
    if (!_statusCtrl.isClosed) _statusCtrl.add(msg);
  }

  Future<void> _cleanup() async {
    _reconnectTimer?.cancel();
    await _notifySub?.cancel();
    await _connStateSub?.cancel();
    _notifySub   = null;
    _connStateSub = null;
    _cmdChar     = null;
    _connected   = false;
    try { await _device?.disconnect(); } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    _cleanup();
    _dataCtrl.close();
    _connCtrl.close();
    _statusCtrl.close();
  }
}
