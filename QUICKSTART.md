# SmartFlow Quick Start Guide

## 🚀 Get Started in 5 Minutes

### Prerequisites
- Flutter SDK 3.3.0+
- Android Studio / VS Code
- Android device or emulator
- ESP32 device (optional for testing)

---

## Step 1: Installation

```bash
# Clone the repository
git clone https://github.com/yourusername/smartflow.git
cd smartflow

# Install dependencies
flutter pub get

# Check for issues
flutter doctor
```

---

## Step 2: Run the App

```bash
# Connect your device or start emulator
flutter devices

# Run in debug mode
flutter run

# Or run in release mode for better performance
flutter run --release
```

---

## Step 3: First Launch

### Onboarding Flow
1. **Welcome Screen**: Introduction to SmartFlow
2. **Features Overview**: Learn about key capabilities
3. **Smart Automation**: Understand automated controls
4. **Analytics**: Discover predictive features
5. **Get Started**: Enter the main app

### Initial Setup
- The app will request necessary permissions
- Grant location, Bluetooth, and notification permissions
- These are required for ESP32 connectivity

---

## Step 4: Connect to ESP32

### Option A: WiFi Connection
1. Tap **Dashboard** → **WiFi** button
2. Scan for available networks
3. Connect to your ESP32's WiFi
4. Enter IP address (default: `192.168.4.1`)
5. Connection status will show "Online"

### Option B: Bluetooth Connection
1. Tap **Dashboard** → **Bluetooth** button
2. Scan for BLE devices
3. Select your ESP32 device
4. Pair and connect
5. Data will start flowing

---

## Step 5: Explore Features

### Dashboard
- View real-time occupancy
- See predictive analytics
- Monitor connection status
- Set maximum capacity
- View recent activity

### Live Monitor
- Real-time count updates
- Flow rate visualization
- Historical trends
- Radial gauge display

### Advanced Analytics
- Select date range
- View statistical insights
- Analyze hourly patterns
- Identify peak hours
- Detect anomalies

### Controls
- Open/close gate manually
- Reset counter
- Adjust settings
- Configure thresholds

### Alerts
- View all notifications
- Acknowledge alerts
- Filter by status
- Clear old alerts

### Settings
- Change theme (Light/Dark/System)
- Manage data storage
- Configure analytics
- View app information

---

## 📊 Understanding the Dashboard

### Status Banner
- **Green**: Normal operations
- **Orange**: High occupancy warning
- **Red**: Critical - at capacity

### Main Stats
- **Current Occupancy**: Live count
- **Available**: Remaining capacity
- **Flow Rate**: People per minute

### Predictive Card
- **Predicted Count**: 30-min forecast
- **Confidence**: Prediction accuracy
- **Trend**: Direction indicator

---

## 🔧 Configuration

### Set Maximum Capacity
1. Go to **Dashboard**
2. Scroll to "Capacity Settings"
3. Enter your venue's max capacity
4. Tap "Update Capacity"
5. ESP32 will be notified

### Adjust Thresholds
1. Go to **Settings**
2. Navigate to "Analytics" section
3. Modify thresholds:
   - High Occupancy: 80% (default)
   - Critical: 95% (default)
4. Changes apply immediately

### Change ESP32 IP
1. Go to **Settings**
2. Find "Connection" section
3. Tap "ESP32 IP Address"
4. Enter new IP
5. Reconnect to apply

---

## 📱 Testing Without Hardware

### Demo Mode
The app works without ESP32 for testing:

1. **Mock Data**: App shows sample data
2. **UI Testing**: All screens functional
3. **Analytics**: Uses simulated history
4. **Offline Mode**: Full UI available

### Generate Test Data
```dart
// In your code, you can insert test data:
final dbService = DatabaseService.instance;

for (int i = 0; i < 100; i++) {
  await dbService.insertOccupancyData(
    OccupancyData(
      currentCount: Random().nextInt(200),
      maxCapacity: 200,
      flowRatePpm: Random().nextDouble() * 20,
      status: 'SAFE',
    ),
  );
}
```

---

## 🎨 Customization

### Change Theme
1. Open **Settings**
2. Tap theme selector
3. Choose: Light / Dark / System
4. Theme applies instantly

### Modify Colors
Edit `lib/core/theme.dart`:
```dart
static const primaryBlue = Color(0xFF2563EB);    // Your color
static const secondaryTeal = Color(0xFF14B8A6);  // Your color
```

### Adjust Analytics
Edit `lib/core/constants.dart`:
```dart
static const int predictionWindowMinutes = 30;  // Your value
static const double highOccupancyThreshold = 0.8;  // Your value
```

---

## 🐛 Troubleshooting

### Connection Issues

**Problem**: Can't connect to ESP32
- ✅ Check ESP32 is powered on
- ✅ Verify IP address is correct
- ✅ Ensure WiFi/Bluetooth is enabled
- ✅ Check permissions are granted
- ✅ Try restarting the app

**Problem**: Connection drops frequently
- ✅ Check WiFi signal strength
- ✅ Reduce distance to ESP32
- ✅ Verify ESP32 firmware is stable
- ✅ Check for interference

### Data Issues

**Problem**: No historical data showing
- ✅ Ensure connection is established
- ✅ Wait for data to accumulate
- ✅ Check database permissions
- ✅ Try clearing and reconnecting

**Problem**: Analytics not updating
- ✅ Verify sufficient data points (10+)
- ✅ Check date range selection
- ✅ Refresh the screen
- ✅ Restart the app

### UI Issues

**Problem**: Overflows or layout issues
- ✅ Update to latest version
- ✅ Clear app cache
- ✅ Reinstall the app
- ✅ Report the issue on GitHub

---

## 📚 Learn More

### Documentation
- [README.md](README.md) - Full documentation
- [CHANGELOG.md](CHANGELOG.md) - Version history
- [API Documentation](docs/API.md) - ESP32 protocol

### Code Examples
- [Analytics Service](lib/services/analytics_service.dart)
- [Database Service](lib/services/database_service.dart)
- [WebSocket Service](lib/services/arduino_cloud_service.dart)

### Video Tutorials
- Coming soon!

---

## 🎓 For Students

### Learning Path

1. **Week 1**: Understand Flutter basics
   - Widgets and layouts
   - State management with Riverpod
   - Navigation

2. **Week 2**: Database integration
   - SQLite setup
   - CRUD operations
   - Query optimization

3. **Week 3**: Real-time communication
   - WebSocket implementation
   - Bluetooth LE
   - Error handling

4. **Week 4**: Analytics & ML
   - Linear regression
   - Statistical analysis
   - Data visualization

5. **Week 5**: UI/UX polish
   - Material Design 3
   - Animations
   - Responsive design

### Project Ideas

1. **Extend Analytics**:
   - Add ARIMA forecasting
   - Implement clustering
   - Create heatmaps

2. **Add Features**:
   - Multi-location support
   - User authentication
   - Cloud sync

3. **Improve UI**:
   - Custom animations
   - Advanced charts
   - Accessibility features

4. **IoT Integration**:
   - Multiple sensors
   - Camera integration
   - Environmental monitoring

---

## 🤝 Contributing

### Report Issues
- Use GitHub Issues
- Provide detailed description
- Include screenshots
- Share error logs

### Submit Pull Requests
1. Fork the repository
2. Create feature branch
3. Make your changes
4. Test thoroughly
5. Submit PR with description

---

## 📞 Support

### Get Help
- 📧 Email: support@smartflow.app
- 💬 Discord: [Join our community]
- 🐛 Issues: [GitHub Issues]
- 📖 Docs: [Documentation]

### Community
- Share your projects
- Ask questions
- Help others
- Contribute code

---

## ✅ Checklist

Before deploying to production:

- [ ] Test all connectivity options
- [ ] Verify data persistence
- [ ] Check analytics accuracy
- [ ] Test on multiple devices
- [ ] Review permissions
- [ ] Update ESP32 firmware
- [ ] Configure production IP
- [ ] Set appropriate thresholds
- [ ] Test alert system
- [ ] Backup database
- [ ] Document custom changes
- [ ] Train end users

---

## 🎉 You're Ready!

You now have SmartFlow up and running. Explore the features, customize to your needs, and build something amazing!

**Next Steps**:
1. Connect your ESP32 device
2. Set your venue capacity
3. Monitor real-time data
4. Analyze patterns
5. Optimize operations

---

**SmartFlow** - Intelligent Monitoring Made Simple

Made with ❤️ using Flutter
