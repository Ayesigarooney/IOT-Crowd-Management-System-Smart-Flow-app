import 'package:flutter/material.dart';
import 'occupancy_data.dart';

class DeviceModel {
  final String deviceId;
  final String deviceName;
  final String location;
  final String ipAddress;
  final int port;
  final bool isConnected;
  final DateTime lastSeen;
  final OccupancyData? latestData;
  final int? wifiRssi;
  final bool isActive;

  // ── Identity fields reported live by the ESP32 ──────────────────────────
  /// The Device ID currently stored on the ESP32's flash.
  final String? esp32DeviceId;
  /// The Device Name currently stored on the ESP32's flash.
  final String? esp32DeviceName;
  /// The Location currently stored on the ESP32's flash.
  final String? esp32Location;

  DeviceModel({
    required this.deviceId,
    required this.deviceName,
    required this.location,
    required this.ipAddress,
    this.port = 81,
    this.isConnected = false,
    required this.lastSeen,
    this.latestData,
    this.wifiRssi,
    this.isActive = false,
    this.esp32DeviceId,
    this.esp32DeviceName,
    this.esp32Location,
  });

  DeviceModel copyWith({
    String? deviceId,
    String? deviceName,
    String? location,
    String? ipAddress,
    int? port,
    bool? isConnected,
    DateTime? lastSeen,
    OccupancyData? latestData,
    int? wifiRssi,
    bool? isActive,
    String? esp32DeviceId,
    String? esp32DeviceName,
    String? esp32Location,
  }) {
    return DeviceModel(
      deviceId:       deviceId       ?? this.deviceId,
      deviceName:     deviceName     ?? this.deviceName,
      location:       location       ?? this.location,
      ipAddress:      ipAddress      ?? this.ipAddress,
      port:           port           ?? this.port,
      isConnected:    isConnected    ?? this.isConnected,
      lastSeen:       lastSeen       ?? this.lastSeen,
      latestData:     latestData     ?? this.latestData,
      wifiRssi:       wifiRssi       ?? this.wifiRssi,
      isActive:       isActive       ?? this.isActive,
      esp32DeviceId:  esp32DeviceId  ?? this.esp32DeviceId,
      esp32DeviceName:esp32DeviceName?? this.esp32DeviceName,
      esp32Location:  esp32Location  ?? this.esp32Location,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'deviceId':       deviceId,
      'deviceName':     deviceName,
      'location':       location,
      'ipAddress':      ipAddress,
      'port':           port,
      'isConnected':    isConnected,
      'lastSeen':       lastSeen.millisecondsSinceEpoch,
      'wifiRssi':       wifiRssi,
      'isActive':       isActive,
      'esp32DeviceId':  esp32DeviceId,
      'esp32DeviceName':esp32DeviceName,
      'esp32Location':  esp32Location,
    };
  }

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      deviceId:       json['deviceId']       as String,
      deviceName:     json['deviceName']     as String,
      location:       json['location']       as String,
      ipAddress:      json['ipAddress']      as String,
      port:           json['port']           as int? ?? 81,
      isConnected:    json['isConnected']    as bool? ?? false,
      lastSeen:       DateTime.fromMillisecondsSinceEpoch(json['lastSeen'] as int),
      wifiRssi:       json['wifiRssi']       as int?,
      isActive:       json['isActive']       as bool? ?? false,
      esp32DeviceId:  json['esp32DeviceId']  as String?,
      esp32DeviceName:json['esp32DeviceName']as String?,
      esp32Location:  json['esp32Location']  as String?,
    );
  }

  String get statusText {
    if (!isConnected) return 'Offline';
    if (latestData == null) return 'Connecting...';
    return 'Online';
  }

  Color get statusColor {
    if (!isConnected) return Colors.red;
    if (latestData == null) return Colors.orange;
    return Colors.green;
  }

  String get connectionQuality {
    if (wifiRssi == null) return 'Unknown';
    if (wifiRssi! >= -50) return 'Excellent';
    if (wifiRssi! >= -60) return 'Good';
    if (wifiRssi! >= -70) return 'Fair';
    return 'Poor';
  }
}
