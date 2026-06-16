# 🚀 SmartFlow - Quick Start Guide

## ⚡ 30-Second Start

```bash
# Run the app
flutter run

# That's it! App is ready to use.
```

---

## 📱 First Time Setup (5 Minutes)

### Step 1: Launch App
The app is already installed on your Samsung device. Just run:
```bash
flutter run
```

### Step 2: Grant Permissions
When the app starts, it will ask for:
- ✅ Location (for WiFi scanning)
- ✅ Bluetooth (for ESP32 connection)
- ✅ Notifications (for alerts)

Tap "Allow" for each permission.

### Step 3: Complete Onboarding
- Swipe through the welcome screens
- Tap "Get Started"

### Step 4: Explore the App
Navigate through:
- 📊 **Dashboard** - Overview and stats
- 📈 **Live Monitor** - Real-time data
- 🔬 **Analytics** - Insights and predictions
- 🎛️ **Controls** - Gate control with timing
- 🔔 **Alerts** - Real-time notifications
- ⚙️ **Settings** - App configuration

---

## 🔌 Connect ESP32 (Optional)

### Upload Firmware
1. Open Arduino IDE
2. Open `esp32_firmware/smartflow_esp32.ino`
3. Select ESP32 board
4. Click Upload

### Add Device
1. In app, go to Settings → Device Manager
2. Tap "Add Device"
3. Enter device details:
   - **Name**: Main Entrance
   - **Location**: Building A
   - **IP**: 192.168.4.1 (default)
4. Tap "Save"

### Connect
1. Connect to "SmartFlow-ESP32" WiFi
2. App will auto-connect via WebSocket
3. Real-time data will start flowing

---

## 🎯 Key Features

### 1. Multi-Device Support
- Add multiple ESP32 devices
- Switch between devices
- View aggregated statistics
- Manage from Device Manager

### 2. Timed Gate Control
- Open gate for custom duration (1-30 seconds)
- Close gate for custom duration (1-60 seconds)
- Separate controls for entry/exit
- Visual feedback with sliders

### 3. Configurable Alerts
- Set high occupancy threshold (50-100%)
- Set critical occupancy threshold (80-100%)
- Set high flow rate threshold (10-100 PPM)
- Enable/disable notifications
- Configure sound and vibration

### 4. Advanced Analytics
- Predictive analytics (ML)
- Statistical analysis
- Anomaly detection
- Peak hour analysis
- Trend detection

### 5. Data Export
- Export to CSV with all data
- Generate professional PDF reports
- Share via any app
- Date range filtering

---

## 🎨 Customize

### Change Theme
- Go to Settings
- Tap "Theme"
- Choose: Light / Dark / System

### Configure Alerts
- Go to Settings → Alert Settings
- Adjust thresholds with sliders
- Enable/disable notifications
- Save settings

### Set Capacity
- Go to Settings
- Tap "Maximum Capacity"
- Enter your venue capacity
- Save

---

## 🔧 Common Tasks

### Test Gate Control
1. Go to Controls screen
2. Select gate (Entry/Exit)
3. Set duration with slider
4. Tap "Open Gate" or "Close Gate"
5. Gate will auto-close after duration

### View Analytics
1. Go to Analytics screen
2. Scroll to see:
   - Current statistics
   - Predictions
   - Peak hours
   - Trends
3. Tap "Advanced Analytics" for more

### Export Data
1. Go to Settings
2. Tap "Export Data"
3. Choose format (CSV or PDF)
4. Select date range
5. Tap "Export"
6. Share or save

### Add Another Device
1. Go to Settings → Device Manager
2. Tap "Add Device"
3. Enter device details
4. Tap "Save"
5. Switch between devices with dropdown

---

## 📊 ESP32 Commands

### Gate Control
```json
// Open entry gate for 5 seconds
{"cmd": "open_gate", "gate": "entry", "duration_ms": 5000}

// Close exit gate for 10 seconds
{"cmd": "close_gate", "gate": "exit", "duration_ms": 10000}
```

### Configuration
```json
// Set alert thresholds
{"cmd": "set_thresholds", "high_occupancy": 0.8, "critical_occupancy": 0.95, "high_flow_rate": 50.0}

// Set device info
{"cmd": "set_device_info", "device_id": "SF-001", "device_name": "Main Entrance", "location": "Building A"}

// Set default gate timing
{"cmd": "set_gate_timing", "open_duration_ms": 3000, "close_duration_ms": 5000}
```

### System
```json
// Set capacity
{"type": "capacity", "value": 200}

// Reset counter
{"cmd": "reset_counter"}

// Ping
{"ping": true}
```

---

## 🐛 Troubleshooting

### App Won't Build
```bash
flutter clean
flutter pub get
flutter run
```

### Can't Connect to ESP32
1. Check ESP32 is powered on
2. Connect to "SmartFlow-ESP32" WiFi
3. Verify IP address (default: 192.168.4.1)
4. Check device is added in Device Manager

### Permissions Denied
1. Go to phone Settings
2. Apps → SmartFlow
3. Permissions
4. Enable all permissions

### Data Not Showing
1. Check ESP32 connection
2. Verify WebSocket is connected
3. Check device status in Device Manager
4. Try reconnecting

---

## 💡 Pro Tips

### Development
- Press `r` for hot reload (instant updates)
- Press `R` for hot restart (full restart)
- Press `q` to quit
- Use `flutter logs` for detailed logs

### Testing
- Test without ESP32 first (UI works standalone)
- Use sample data to test analytics
- Test theme switching
- Test all screens

### Performance
- Close unused apps
- Clear app cache if slow
- Use release build for production
- Monitor battery usage

---

## 📱 Screens Overview

### Dashboard
- Current occupancy
- Flow rate
- Capacity status
- Quick stats
- Status banner

### Live Monitor
- Real-time graph
- Current count
- Entry/Exit rates
- Connection status

### Analytics
- Statistics summary
- Predictions
- Peak hours
- Trends
- Anomalies

### Controls
- Open gate with timing
- Close gate with timing
- Entry/Exit selection
- Duration sliders
- Reset counter

### Alerts
- Real-time alerts
- Alert history
- Filter by status
- Swipe to dismiss
- Acknowledge alerts

### Settings
- Theme selection
- Device Manager
- Alert Settings
- Export Data
- App info

---

## 🎯 Quick Actions

### Run App
```bash
flutter run
```

### Build Release
```bash
flutter build apk --release
```

### View Logs
```bash
flutter logs
```

### Clean Build
```bash
flutter clean && flutter pub get && flutter run
```

---

## 📚 Documentation

- 📖 [README.md](README.md) - Full documentation
- ✅ [READY_TO_USE.md](READY_TO_USE.md) - Build status
- 🚀 [QUICKSTART.md](QUICKSTART.md) - Detailed setup
- 📊 [FEATURES.md](FEATURES.md) - All features
- 🔧 [BUILD_INSTRUCTIONS.md](BUILD_INSTRUCTIONS.md) - Build help

---

## 🎊 You're All Set!

**SmartFlow is ready to use!**

### What You Can Do Now
1. ✅ Run the app
2. ✅ Explore all features
3. ✅ Connect ESP32 (optional)
4. ✅ Test gate control
5. ✅ Export data
6. ✅ Customize settings

### Need Help?
- Check documentation files
- Review code comments
- Test with sample data
- Read error messages

---

**SmartFlow v2.0** - Intelligent Monitoring. Predictive Analytics.

*Made with ❤️ using Flutter & ESP32*

---

**Status**: ✅ READY  
**Build**: ✅ SUCCESS  
**Device**: Samsung SM A165F  
**Date**: May 5, 2026

**Happy Monitoring! 🚀**
