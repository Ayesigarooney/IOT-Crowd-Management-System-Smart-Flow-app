import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as ws_status;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';
import '../models/occupancy_data.dart';
import '../services/notification_service.dart';
import 'database_service.dart';

class ArduinoCloudService {
  WebSocketChannel? _channel;

  final _dataController       = StreamController<OccupancyData>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();

  Stream<OccupancyData> get dataStream       => _dataController.stream;
  Stream<bool>          get connectionStream => _connectionController.stream;

  bool _isConnected         = false;
  bool _hasReceivedRealData = false;
  bool _disposed            = false;

  Timer? _simulationTimer;
  bool _simulationEnabled = true;

  /// True only once a real JSON payload has arrived from the ESP32.
  bool get isConnected => _isConnected && _hasReceivedRealData;

  OccupancyData _currentData = OccupancyData(
    currentCount: 0,
    maxCapacity:  AppConstants.defaultMaxCapacity,
    flowRatePpm:  0,
    status:       "OFFLINE",
  );

  OccupancyData get currentData => _currentData;

  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int    _reconnectAttempts = 0;

  // ── CONNECT ────────────────────────────────────────────────────
  /// Connects to the ESP32 WebSocket.
  /// Always reads the latest saved IP from SharedPreferences so that
  /// a WiFi scan that discovers a new IP is immediately honoured.
  Future<void> connect() async {
    if (_disposed) return;

    _hasReceivedRealData = false;
    _reconnectTimer?.cancel();

    // Always load the freshest IP — it may have been updated by WiFi scan
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('esp32_ip') ?? AppConstants.esp32Ip;
    AppConstants.esp32Ip = ip; // keep in-memory constant in sync

    _simulationEnabled = prefs.getBool('enable_simulation') ?? true;
    _startSimulation();

    await _doConnect(ip);
  }

  Future<void> _doConnect(String ip) async {
    if (_disposed) return;

    // Close any existing channel cleanly before opening a new one
    await _closeChannel();

    try {
      final wsUri = Uri(scheme: 'ws', host: ip, port: 81, path: '/');
      _channel = WebSocketChannel.connect(wsUri);

      // Mark socket-level connected immediately; isConnected stays false
      // until the first real data packet arrives.
      _isConnected = true;
      print("🔌 WebSocket connecting to $ip:81");

      _channel!.stream.listen(
        (message) => _handleMessage(message),
        onError: (error) {
          print("❌ WebSocket Error: $error");
          _setConnection(false);
          _scheduleReconnect();
        },
        onDone: () {
          print("⚠️ WebSocket Closed");
          _setConnection(false);
          _scheduleReconnect();
        },
        cancelOnError: false,
      );

      _startHeartbeat();
    } catch (e) {
      print("❌ Connection Failed: $e");
      _setConnection(false);
      _scheduleReconnect();
    }
  }

  // ── RECONNECT WITH BACK-OFF ────────────────────────────────────
  void _scheduleReconnect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();

    // Exponential back-off: 3s, 5s, 8s, 12s … capped at 30s
    final delay = Duration(
      seconds: (_reconnectAttempts < 5)
          ? [3, 5, 8, 12, 20][_reconnectAttempts]
          : 30,
    );
    _reconnectAttempts++;

    print("🔄 Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts)");
    _reconnectTimer = Timer(delay, () {
      if (!_disposed && !_isConnected) connect();
    });
  }

  // ── UPDATE IP AND RECONNECT ────────────────────────────────────
  /// Called by the WiFi scan screen after it discovers the ESP32's IP.
  /// Saves the IP, updates the in-memory constant, and reconnects immediately.
  Future<void> updateIpAndReconnect(String newIp) async {
    if (_disposed) return;
    print("📡 Updating ESP32 IP to $newIp and reconnecting");

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('esp32_ip', newIp);
    AppConstants.esp32Ip = newIp;

    _reconnectAttempts = 0; // reset back-off
    await _doConnect(newIp);
  }

  // ── MESSAGE HANDLER ────────────────────────────────────────────
  void _handleMessage(dynamic message) {
    if (_disposed) return;
    try {
      final Map<String, dynamic> json = jsonDecode(message);

      // ── Alert packets (type == "alert") ───────────────────────
      if (json.containsKey('type') && json['type'] == 'alert') {
        final alertType  = json['alert_type'] as String? ?? '';
        final deviceName = json['device_name'] as String? ?? 'SmartFlow';
        final messageText = json['message'] as String? ?? 'Alert: $alertType';

        // 1-minute sustained full — trigger voice + notification
        if (alertType == 'FULL_1MIN') {
          NotificationService.instance.triggerFullOneMinuteAlert(
            deviceName:   deviceName,
            currentCount: _currentData.currentCount,
            maxCapacity:  _currentData.maxCapacity,
          );
        } else {
          final level = (alertType == 'CRITICAL' || alertType == 'FULL') ? 'critical' : 'warning';
          DatabaseService.instance.insertAlert(level, '[$deviceName] $messageText');
        }

        print("[WS] Alert [$alertType]: $messageText");
        return;
      }

      // ── State packets ─────────────────────────────────────────
      // Skip packets that have no occupancy data
      if (!json.containsKey('current_count')) return;

      // First real data packet — mark as fully connected
      if (!_hasReceivedRealData) {
        _hasReceivedRealData = true;
        _reconnectAttempts = 0;
        _connectionController.add(true);
        print("✅ WebSocket live — data flowing from ${AppConstants.esp32Ip}");
        _simulationTimer?.cancel();
      }

      _currentData = OccupancyData(
        currentCount:           (json['current_count']             ?? _currentData.currentCount)  as int,
        maxCapacity:            (json['max_capacity']              ?? _currentData.maxCapacity)   as int,
        flowRatePpm:            (json['flow_rate_ppm']             ?? _currentData.flowRatePpm).toDouble(),
        status:                  json['status']                    ?? _currentData.status,
        gateMode:                json['gate_mode']                 ?? _currentData.gateMode,
        deviceName:              json['device_name']              ?? _currentData.deviceName,
        estimatedMinutesToFull: (json['estimated_minutes_to_full'] ?? _currentData.estimatedMinutesToFull) as int,
        recommendation:          json['recommendation']            ?? _currentData.recommendation,
        gateLog: (json['gate_log'] is List)
            ? List<String>.from(json['gate_log'])
            : _currentData.gateLog,
        wifiRssi: json['wifi_rssi'] ?? _currentData.wifiRssi,
      );

      _dataController.add(_currentData);
    } catch (e) {
      print("JSON Parse Error: $e");
    }
  }

  // ── SEND COMMAND ───────────────────────────────────────────────
  void sendCommand(Map<String, dynamic> command) {
    if (_channel != null && _isConnected) {
      final payload = jsonEncode(command);
      _channel!.sink.add(payload);
      print("[WS] Sent: $payload");
    } else {
      print("[WS] Cannot send — not connected");
    }
  }

  // ── INTERNAL ───────────────────────────────────────────────────
  void _setConnection(bool state) {
    _isConnected = state;
    if (!state) _hasReceivedRealData = false;
    if (!_disposed) _connectionController.add(false);
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (_isConnected && !_disposed) {
        sendCommand({"ping": true});
      }
    });
  }

  Future<void> _closeChannel() async {
    _heartbeatTimer?.cancel();
    _simulationTimer?.cancel();
    try {
      await _channel?.sink.close(ws_status.goingAway);
    } catch (_) {}
    _channel = null;
    _isConnected = false;
    _hasReceivedRealData = false;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _simulationTimer?.cancel();
    _channel?.sink.close(ws_status.goingAway);
    _dataController.close();
    _connectionController.close();
  }

  void _startSimulation() {
    _simulationTimer?.cancel();
    if (!_simulationEnabled || _disposed || isConnected) return;

    _simulationTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (_disposed || isConnected) {
        _simulationTimer?.cancel();
        return;
      }

      final random = Random();
      final delta = random.nextInt(5) - 2; // -2, -1, 0, 1, 2
      int count = _currentData.currentCount + delta;
      
      final maxCap = _currentData.maxCapacity > 0 ? _currentData.maxCapacity : AppConstants.defaultMaxCapacity;
      
      if (count < 0) count = 0;
      if (count > maxCap) count = maxCap;

      final updated = _currentData.copyWith(
        currentCount: count,
        maxCapacity: maxCap,
        flowRatePpm: delta.abs().toDouble(),
        status: count >= maxCap
            ? "FULL"
            : count >= (maxCap * 0.8)
                ? "WARNING"
                : "SAFE",
        gateMode: "AUTO",
        deviceName: "Main Entrance",
        gateLog: delta != 0
            ? ['${delta > 0 ? "Entry" : "Exit"} detected at ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}:${DateTime.now().second.toString().padLeft(2, '0')}']
            : _currentData.gateLog,
      );

      _currentData = updated;
      _dataController.add(updated);

      await DatabaseService.instance.insertOccupancyData(updated);
    });
  }

  Future<void> toggleSimulation(bool enabled) async {
    _simulationEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('enable_simulation', enabled);
    if (enabled) {
      _startSimulation();
    } else {
      _simulationTimer?.cancel();
    }
  }
}
