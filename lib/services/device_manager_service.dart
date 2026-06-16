import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/device_model.dart';
import '../models/occupancy_data.dart';

class DeviceManagerService {
  final Map<String, DeviceConnection> _connections = {};
  final _devicesController = StreamController<List<DeviceModel>>.broadcast();
  final _aggregatedDataController = StreamController<Map<String, OccupancyData>>.broadcast();
  
  List<DeviceModel> _devices = [];
  String? _activeDeviceId;

  Stream<List<DeviceModel>> get devicesStream => _devicesController.stream;
  Stream<Map<String, OccupancyData>> get aggregatedDataStream => _aggregatedDataController.stream;
  
  List<DeviceModel> get devices => _devices;
  String? get activeDeviceId => _activeDeviceId;
  DeviceModel? get activeDevice => _devices.firstWhere(
    (d) => d.deviceId == _activeDeviceId,
    orElse: () => _devices.isNotEmpty ? _devices.first : throw Exception('No devices'),
  );

  DeviceManagerService() {
    _loadDevices();
  }

  // Load saved devices from preferences
  Future<void> _loadDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final devicesJson = prefs.getStringList('devices') ?? [];
    
    _devices = devicesJson.map((json) {
      return DeviceModel.fromJson(jsonDecode(json));
    }).toList();
    
    _activeDeviceId = prefs.getString('activeDeviceId');
    
    // Auto-connect to all devices
    for (final device in _devices) {
      connectToDevice(device.deviceId);
    }
    
    _devicesController.add(_devices);
  }

  // Save devices to preferences
  Future<void> _saveDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final devicesJson = _devices.map((d) => jsonEncode(d.toJson())).toList();
    await prefs.setStringList('devices', devicesJson);
    
    if (_activeDeviceId != null) {
      await prefs.setString('activeDeviceId', _activeDeviceId!);
    }
  }

  // Add a new device
  Future<void> addDevice({
    required String deviceId,
    required String deviceName,
    required String location,
    required String ipAddress,
    int port = 81,
  }) async {
    final device = DeviceModel(
      deviceId: deviceId,
      deviceName: deviceName,
      location: location,
      ipAddress: ipAddress,
      port: port,
      lastSeen: DateTime.now(),
      isActive: _devices.isEmpty, // First device is active by default
    );

    _devices.add(device);
    
    if (_activeDeviceId == null) {
      _activeDeviceId = deviceId;
    }
    
    await _saveDevices();
    _devicesController.add(_devices);
    
    // Connect to the new device
    connectToDevice(deviceId);
  }

  // Remove a device
  Future<void> removeDevice(String deviceId) async {
    _devices.removeWhere((d) => d.deviceId == deviceId);
    
    // Disconnect
    _connections[deviceId]?.disconnect();
    _connections.remove(deviceId);
    
    // If active device was removed, set new active
    if (_activeDeviceId == deviceId && _devices.isNotEmpty) {
      _activeDeviceId = _devices.first.deviceId;
    }
    
    await _saveDevices();
    _devicesController.add(_devices);
  }

  // Update device info
  Future<void> updateDevice(String deviceId, {
    String? deviceName,
    String? location,
    String? ipAddress,
    int? port,
  }) async {
    final index = _devices.indexWhere((d) => d.deviceId == deviceId);
    if (index == -1) return;

    final oldDevice = _devices[index];
    _devices[index] = oldDevice.copyWith(
      deviceName: deviceName,
      location: location,
      ipAddress: ipAddress,
      port: port,
    );

    await _saveDevices();
    _devicesController.add(_devices);

    // Reconnect if IP changed
    if (ipAddress != null || port != null) {
      _connections[deviceId]?.disconnect();
      connectToDevice(deviceId);
    }
  }

  // Set active device
  Future<void> setActiveDevice(String deviceId) async {
    _activeDeviceId = deviceId;
    
    // Update isActive flag
    _devices = _devices.map((d) {
      return d.copyWith(isActive: d.deviceId == deviceId);
    }).toList();
    
    await _saveDevices();
    _devicesController.add(_devices);
  }

  // Connect to a device
  void connectToDevice(String deviceId) {
    final device = _devices.firstWhere((d) => d.deviceId == deviceId);
    
    if (_connections.containsKey(deviceId)) {
      _connections[deviceId]!.disconnect();
    }

    final connection = DeviceConnection(
      device: device,
      onDataReceived: (data, rawJson) => _handleDeviceData(deviceId, data, rawJson),
      onConnectionChanged: (isConnected) => _handleConnectionChanged(deviceId, isConnected),
    );

    _connections[deviceId] = connection;
    connection.connect();
  }

  // Disconnect from a device
  void disconnectDevice(String deviceId) {
    _connections[deviceId]?.disconnect();
  }

  // Handle data from device
  void _handleDeviceData(String deviceId, OccupancyData data, Map<String, dynamic> rawJson) {
    final index = _devices.indexWhere((d) => d.deviceId == deviceId);
    if (index == -1) return;

    _devices[index] = _devices[index].copyWith(
      latestData:      data,
      lastSeen:        DateTime.now(),
      wifiRssi:        data.wifiRssi,
      // Capture identity fields broadcast by the ESP32
      esp32DeviceId:   rawJson['device_id']   as String?,
      esp32DeviceName: rawJson['device_name'] as String?,
      esp32Location:   rawJson['location']    as String?,
    );

    _devicesController.add(_devices);

    // Update aggregated data
    final aggregated = <String, OccupancyData>{};
    for (final device in _devices) {
      if (device.latestData != null) {
        aggregated[device.deviceId] = device.latestData!;
      }
    }
    _aggregatedDataController.add(aggregated);
  }

  // Handle connection status change
  void _handleConnectionChanged(String deviceId, bool isConnected) {
    final index = _devices.indexWhere((d) => d.deviceId == deviceId);
    if (index == -1) return;

    _devices[index] = _devices[index].copyWith(
      isConnected: isConnected,
      lastSeen: DateTime.now(),
    );

    _devicesController.add(_devices);
  }

  // Get aggregated statistics
  Map<String, dynamic> getAggregatedStats() {
    int totalCount = 0;
    int totalCapacity = 0;
    double avgFlowRate = 0;
    int connectedDevices = 0;

    for (final device in _devices) {
      if (device.latestData != null) {
        totalCount += device.latestData!.currentCount;
        totalCapacity += device.latestData!.maxCapacity;
        avgFlowRate += device.latestData!.flowRatePpm;
        connectedDevices++;
      }
    }

    if (connectedDevices > 0) {
      avgFlowRate /= connectedDevices;
    }

    return {
      'totalCount': totalCount,
      'totalCapacity': totalCapacity,
      'avgFlowRate': avgFlowRate,
      'connectedDevices': connectedDevices,
      'totalDevices': _devices.length,
      'occupancyRate': totalCapacity > 0 ? totalCount / totalCapacity : 0.0,
    };
  }

  // Send a raw command to a specific device
  bool sendCommandToDevice(String deviceId, Map<String, dynamic> command) {
    final conn = _connections[deviceId];
    if (conn == null || !conn.isConnected) return false;
    conn.sendCommand(command);
    return true;
  }

  /// Pushes device identity (ID, name, location) to the physical ESP32 via
  /// the `set_device_info` WebSocket command. The ESP32 saves these to flash.
  /// Returns true if the command was dispatched successfully.
  Future<bool> configureDeviceIdentity({
    required String deviceId,
    required String esp32DeviceId,
    required String esp32Name,
    required String esp32Location,
  }) async {
    final sent = sendCommandToDevice(deviceId, {
      'cmd':         'set_device_info',
      'device_id':   esp32DeviceId,
      'device_name': esp32Name,
      'location':    esp32Location,
    });

    if (sent) {
      // Optimistically update the local model so the UI reflects the change
      // immediately without waiting for the next broadcast.
      final index = _devices.indexWhere((d) => d.deviceId == deviceId);
      if (index != -1) {
        _devices[index] = _devices[index].copyWith(
          esp32DeviceId:   esp32DeviceId,
          esp32DeviceName: esp32Name,
          esp32Location:   esp32Location,
        );
        _devicesController.add(_devices);
        await _saveDevices();
      }
    }

    return sent;
  }

  void dispose() {
    for (final connection in _connections.values) {
      connection.disconnect();
    }
    _devicesController.close();
    _aggregatedDataController.close();
  }
}

// Individual device connection handler
class DeviceConnection {
  final DeviceModel device;
  final Function(OccupancyData, Map<String, dynamic>) onDataReceived;
  final Function(bool) onConnectionChanged;

  WebSocketChannel? _channel;
  Timer? _heartbeatTimer;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  DeviceConnection({
    required this.device,
    required this.onDataReceived,
    required this.onConnectionChanged,
  });

  void connect() {
    try {
      final uri = Uri(scheme: 'ws', host: device.ipAddress, port: device.port);
      _channel = WebSocketChannel.connect(uri);
      _isConnected = true;
      onConnectionChanged(true);

      _channel!.stream.listen(
        (message) => _handleMessage(message),
        onError: (error) {
          _isConnected = false;
          onConnectionChanged(false);
        },
        onDone: () {
          _isConnected = false;
          onConnectionChanged(false);
          _tryReconnect();
        },
      );

      _startHeartbeat();
    } catch (e) {
      _isConnected = false;
      onConnectionChanged(false);
    }
  }

  void _handleMessage(dynamic message) {
    try {
      final raw = jsonDecode(message) as Map<String, dynamic>;

      // Skip alert messages
      if (raw['type'] == 'alert') return;

      final data = OccupancyData.fromJson(raw);
      onDataReceived(data, raw);
    } catch (e) {
      print('[Device ${device.deviceId}] Parse error: $e');
    }
  }

  void sendCommand(Map<String, dynamic> command) {
    if (_channel != null && _isConnected) {
      _channel!.sink.add(jsonEncode(command));
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_isConnected) sendCommand({'ping': true});
    });
  }

  void _tryReconnect() {
    Future.delayed(const Duration(seconds: 5), () {
      if (!_isConnected) connect();
    });
  }

  void disconnect() {
    _heartbeatTimer?.cancel();
    _channel?.sink.close();
    _isConnected = false;
    onConnectionChanged(false);
  }
}

// Riverpod provider
final deviceManagerProvider = Provider<DeviceManagerService>((ref) {
  final service = DeviceManagerService();
  ref.onDispose(() => service.dispose());
  return service;
});
