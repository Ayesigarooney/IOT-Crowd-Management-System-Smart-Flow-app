# SmartFlow - Remaining Improvements Implementation Guide

## ✅ Completed

### 1. ESP32 Firmware Updated ✓
**File**: `esp32_firmware/smartflow_esp32.ino`

**Changes Made**:
- ✅ Renamed from CrowdFlow to SmartFlow everywhere
- ✅ Added timed gate control (open/close for set duration)
- ✅ Added multi-device support with device ID, name, and location
- ✅ Added configurable alert thresholds
- ✅ Added preferences storage (saves settings to flash)
- ✅ Enhanced WebSocket protocol with new commands
- ✅ Added forced gate close functionality

**New Commands**:
```json
// Open gate for custom duration
{"cmd": "open_gate", "gate": "entry", "duration_ms": 5000}

// Close gate for custom duration  
{"cmd": "close_gate", "gate": "entry", "duration_ms": 10000}

// Set gate timing defaults
{"cmd": "set_gate_timing", "open_duration_ms": 3000, "close_duration_ms": 5000}

// Configure alert thresholds
{"cmd": "set_thresholds", "high_occupancy": 0.8, "critical_occupancy": 0.95, "high_flow_rate": 50.0}

// Set device info
{"cmd": "set_device_info", "device_id": "SF-001", "device_name": "Main Entrance", "location": "Building A"}
```

### 2. Export Service Enhanced ✓
**File**: `lib/services/export_service.dart`

**Improvements**:
- ✅ Enhanced CSV export with more columns
- ✅ Professional PDF reports with statistics
- ✅ Share functionality
- ✅ Date range filtering

---

## 🔄 To Be Implemented

### 3. Multi-Device/Multi-Location Support

**Create**: `lib/models/device_model.dart`
```dart
class DeviceModel {
  final String deviceId;
  final String deviceName;
  final String location;
  final String ipAddress;
  final bool isConnected;
  final DateTime lastSeen;
  final OccupancyData? latestData;
  
  // Methods for device management
}
```

**Create**: `lib/services/device_manager_service.dart`
```dart
class DeviceManagerService {
  // Manage multiple ESP32 devices
  // Connect to multiple WebSockets
  // Aggregate data from all devices
  // Switch between devices
}
```

**Create**: `lib/screens/devices_manager_screen.dart`
- List all devices
- Add new device
- Edit device info
- View device status
- Switch active device

### 4. Configurable Alert Thresholds

**Create**: `lib/screens/alert_settings_screen.dart`
```dart
// UI for configuring:
- High occupancy threshold (slider 0-100%)
- Critical occupancy threshold (slider 0-100%)
- High flow rate threshold (input field)
- Alert notification settings
- Sound/vibration preferences
```

**Update**: `lib/services/arduino_cloud_service.dart`
```dart
// Add method to send threshold configuration to ESP32
void configureThresholds({
  double? highOccupancy,
  double? criticalOccupancy,
  double? highFlowRate,
}) {
  sendCommand({
    "cmd": "set_thresholds",
    "high_occupancy": highOccupancy,
    "critical_occupancy": criticalOccupancy,
    "high_flow_rate": highFlowRate,
  });
}
```

### 5. Gate Control with Timing

**Update**: `lib/screens/controls_screen.dart`
```dart
// Add UI elements:
- Open gate button with duration input
- Close gate button with duration input
- Default timing configuration
- Visual timer showing remaining time
```

**Add to arduino_cloud_service.dart**:
```dart
void openGate({
  String gate = 'entry',
  int durationMs = 3000,
}) {
  sendCommand({
    "cmd": "open_gate",
    "gate": gate,
    "duration_ms": durationMs,
  });
}

void closeGate({
  String gate = 'entry',
  int durationMs = 5000,
}) {
  sendCommand({
    "cmd": "close_gate",
    "gate": gate,
    "duration_ms": durationMs,
  });
}
```

### 6. Alert Screen WebSocket Integration

**Update**: `lib/screens/alerts_screen_new.dart`
```dart
// Add WebSocket listener for real-time alerts
@override
void initState() {
  super.initState();
  _loadAlerts();
  _listenToWebSocket();
}

void _listenToWebSocket() {
  final service = ref.read(websocketServiceProvider);
  service.dataStream.listen((data) {
    // Check if it's an alert message
    if (data contains alert info) {
      // Add to database
      // Show notification
      // Refresh UI
    }
  });
}
```

### 7. Package Name Change

**Update**: `android/app/build.gradle.kts`
```kotlin
android {
    namespace = "com.smartflow.app"  // Change from crowdflow
    defaultConfig {
        applicationId = "com.smartflow.app"
        // ...
    }
}
```

**Rename**: Package directories
```
android/app/src/main/kotlin/com/example/crowdflow/
→
android/app/src/main/kotlin/com/smartflow/app/
```

**Update**: `android/app/src/main/kotlin/com/smartflow/app/MainActivity.kt`
```kotlin
package com.smartflow.app

import io.flutter.embedding.android.FlutterActivity

class MainActivity: FlutterActivity() {
}
```

---

## 📋 Implementation Checklist

### High Priority
- [ ] Implement multi-device support
- [ ] Add configurable alert thresholds UI
- [ ] Implement timed gate control UI
- [ ] Add WebSocket alerts to alerts screen
- [ ] Change Android package name

### Medium Priority
- [ ] Create device manager screen
- [ ] Add device switching functionality
- [ ] Implement alert notification settings
- [ ] Add gate timing configuration UI

### Low Priority
- [ ] Add device discovery (scan network)
- [ ] Implement device grouping
- [ ] Add aggregate statistics across devices
- [ ] Create multi-device dashboard

---

## 🚀 Quick Implementation Guide

### Step 1: Test ESP32 Firmware
1. Upload `esp32_firmware/smartflow_esp32.ino` to your ESP32
2. Open Serial Monitor
3. Verify it starts with "SMARTFLOW ESP32 v4.0"
4. Test new commands via WebSocket

### Step 2: Implement Gate Control UI
```dart
// In controls_screen.dart
ElevatedButton(
  onPressed: () async {
    final duration = await showDialog<int>(
      context: context,
      builder: (context) => DurationPickerDialog(),
    );
    if (duration != null) {
      service.openGate(gate: 'entry', durationMs: duration);
    }
  },
  child: Text('Open Gate'),
)
```

### Step 3: Add Alert Threshold Settings
```dart
// In settings_screen.dart
Slider(
  value: highOccupancyThreshold,
  min: 0.5,
  max: 1.0,
  divisions: 10,
  label: '${(highOccupancyThreshold * 100).toInt()}%',
  onChanged: (value) {
    setState(() => highOccupancyThreshold = value);
  },
  onChangeEnd: (value) {
    service.configureThresholds(highOccupancy: value);
  },
)
```

### Step 4: Implement Multi-Device
```dart
// Create DeviceManagerService
class DeviceManagerService {
  final List<DeviceConnection> _devices = [];
  
  void addDevice(String ip, String name) {
    final device = DeviceConnection(ip, name);
    device.connect();
    _devices.add(device);
  }
  
  Stream<Map<String, OccupancyData>> get aggregatedData {
    // Combine data from all devices
  }
}
```

---

## 📝 Code Snippets

### Duration Picker Dialog
```dart
class DurationPickerDialog extends StatefulWidget {
  @override
  State<DurationPickerDialog> createState() => _DurationPickerDialogState();
}

class _DurationPickerDialogState extends State<DurationPickerDialog> {
  int _seconds = 3;
  
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Select Duration'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${_seconds} seconds'),
          Slider(
            value: _seconds.toDouble(),
            min: 1,
            max: 30,
            divisions: 29,
            onChanged: (value) => setState(() => _seconds = value.toInt()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _seconds * 1000),
          child: Text('OK'),
        ),
      ],
    );
  }
}
```

### Alert Threshold Configuration
```dart
class AlertThresholdSettings extends StatefulWidget {
  @override
  State<AlertThresholdSettings> createState() => _AlertThresholdSettingsState();
}

class _AlertThresholdSettingsState extends State<AlertThresholdSettings> {
  double _highThreshold = 0.8;
  double _criticalThreshold = 0.95;
  double _flowRateThreshold = 50.0;
  
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Alert Thresholds', style: Theme.of(context).textTheme.titleLarge),
            SizedBox(height: 16),
            
            // High Occupancy
            Text('High Occupancy: ${(_highThreshold * 100).toInt()}%'),
            Slider(
              value: _highThreshold,
              min: 0.5,
              max: 1.0,
              onChanged: (v) => setState(() => _highThreshold = v),
            ),
            
            // Critical Occupancy
            Text('Critical: ${(_criticalThreshold * 100).toInt()}%'),
            Slider(
              value: _criticalThreshold,
              min: 0.8,
              max: 1.0,
              onChanged: (v) => setState(() => _criticalThreshold = v),
            ),
            
            // Flow Rate
            Text('High Flow Rate: ${_flowRateThreshold.toInt()} PPM'),
            Slider(
              value: _flowRateThreshold,
              min: 10,
              max: 100,
              onChanged: (v) => setState(() => _flowRateThreshold = v),
            ),
            
            SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saveThresholds,
              child: Text('Save Thresholds'),
            ),
          ],
        ),
      ),
    );
  }
  
  void _saveThresholds() {
    // Send to ESP32
    final service = ref.read(websocketServiceProvider);
    service.sendCommand({
      "cmd": "set_thresholds",
      "high_occupancy": _highThreshold,
      "critical_occupancy": _criticalThreshold,
      "high_flow_rate": _flowRateThreshold,
    });
  }
}
```

---

## 🎯 Testing Checklist

### ESP32 Firmware
- [ ] Uploads without errors
- [ ] Connects to WiFi
- [ ] WebSocket server starts
- [ ] Responds to ping command
- [ ] Gate opens for set duration
- [ ] Gate closes for set duration
- [ ] Thresholds can be configured
- [ ] Device info can be set
- [ ] Preferences persist after reboot

### Flutter App
- [ ] Connects to ESP32
- [ ] Receives real-time data
- [ ] Can open gate with duration
- [ ] Can close gate with duration
- [ ] Threshold settings work
- [ ] Alerts appear in real-time
- [ ] Export CSV works
- [ ] Export PDF works
- [ ] Multi-device support (if implemented)

---

## 📞 Need Help?

Refer to:
- `esp32_firmware/smartflow_esp32.ino` - Complete firmware
- `lib/services/export_service.dart` - Enhanced export
- `BUILD_INSTRUCTIONS.md` - Build help
- `FINAL_STATUS.md` - Current status

---

**SmartFlow v4.0** - Advanced Features Ready!
