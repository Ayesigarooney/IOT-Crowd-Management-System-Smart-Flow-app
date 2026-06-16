# SmartFlow - Advanced Intelligent Crowd Monitoring System

<div align="center">

![SmartFlow Logo](assets/smartflow.png)

**Version 2.0.0** | Advanced Monitoring | Predictive Analytics | Professional Design

[![Flutter](https://img.shields.io/badge/Flutter-3.3.0+-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.0+-0175C2?logo=dart)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

</div>

## 🚀 Overview

SmartFlow is a next-generation intelligent crowd monitoring system designed for computer science students and professionals. It combines real-time IoT data collection with advanced analytics, machine learning predictions, and a professional Material Design 3 interface.

### Key Features

#### 🎯 Core Functionality
- **Real-time Monitoring**: Live occupancy tracking with WebSocket connectivity
- **Dual Connectivity**: Bluetooth LE and WiFi support for ESP32 devices
- **Automated Gate Control**: Smart entry/exit management based on capacity
- **Multi-device Support**: Connect and manage multiple monitoring points

#### 🧠 Advanced Analytics
- **Predictive Analytics**: Linear regression-based occupancy forecasting
- **Trend Analysis**: Real-time trend detection (increasing/decreasing/stable)
- **Anomaly Detection**: Statistical outlier identification using Z-scores
- **Historical Data**: SQLite database with 1000+ data point storage
- **Peak Hour Analysis**: Identify busiest times with hourly distribution
- **Statistical Insights**: Mean, median, mode, standard deviation, variance

#### 📊 Professional UI/UX
- **Material Design 3**: Modern, clean interface with Google Fonts (Inter)
- **Dark/Light Themes**: Fully themed with professional color palette
- **Responsive Layout**: No overflows, proper constraints, smooth animations
- **Advanced Charts**: FL Chart integration for data visualization
- **Status Indicators**: Real-time connection and system status
- **Gradient Designs**: Professional color gradients throughout

#### 📈 Data Management
- **Local Database**: SQLite for historical data persistence
- **Export Options**: CSV and PDF export capabilities
- **Alert System**: Customizable threshold-based notifications
- **Data Caching**: Hive for fast local storage
- **Analytics Cache**: Pre-computed daily statistics

## 🏗️ Architecture

### Technology Stack

```
Frontend:
├── Flutter 3.3.0+
├── Riverpod (State Management)
├── Material Design 3
└── Google Fonts (Inter)

Backend Services:
├── SQLite (Historical Data)
├── Hive (Fast Cache)
├── WebSocket (Real-time)
└── REST API (HTTP)

Analytics:
├── Linear Regression
├── Statistical Analysis
├── Anomaly Detection
└── Trend Prediction

Hardware:
├── ESP32 (IoT Device)
├── IR Sensors
└── Servo Motors
```

### Project Structure

```
lib/
├── core/
│   ├── constants.dart          # App-wide constants
│   ├── theme.dart              # Material Design 3 themes
│   ├── app_state.dart          # Global state management
│   └── utils.dart              # Utility functions
├── models/
│   ├── occupancy_data.dart     # Main data model
│   ├── alert_model.dart        # Alert system model
│   └── analytics_model.dart    # Analytics data structures
├── services/
│   ├── arduino_cloud_service.dart    # WebSocket service
│   ├── database_service.dart         # SQLite operations
│   ├── analytics_service.dart        # ML & statistics
│   ├── connection_service.dart       # BLE/WiFi management
│   ├── export_service.dart           # Data export
│   └── permission_service.dart       # Android permissions
├── providers/
│   ├── app_providers.dart            # Global providers
│   └── occupancy_provider.dart       # Occupancy state
├── screens/
│   ├── onboarding_screen.dart        # Welcome flow
│   ├── main_screen.dart              # Navigation shell
│   ├── dashboard_screen_new.dart     # Main dashboard
│   ├── advanced_analytics_screen.dart # Analytics view
│   ├── live_monitor_screen.dart      # Real-time monitor
│   ├── alerts_screen.dart            # Alert management
│   ├── controls_screen.dart          # Device controls
│   └── settings_screen.dart          # App settings
└── widgets/
    ├── stat_card.dart                # Statistics card
    ├── status_banner.dart            # Status indicator
    ├── trend_indicator.dart          # Trend display
    ├── radial_gauge.dart             # Circular gauge
    └── animated_count.dart           # Number animation
```

## 📱 Screenshots

### Dashboard
- Real-time occupancy display
- Predictive analytics card
- Status banner with connection indicator
- Quick action buttons
- Recent activity log

### Advanced Analytics
- Daily statistics (mean, median, std dev)
- Hourly distribution bar chart
- Peak hours ranking
- Anomaly detection list
- Date range selector

### Live Monitor
- Real-time count updates
- Flow rate visualization
- Radial gauge display
- Historical trend chart

## 🔧 Installation

### Prerequisites

```bash
# Flutter SDK 3.3.0 or higher
flutter --version

# Dart SDK 3.0 or higher
dart --version
```

### Setup

1. **Clone the repository**
```bash
git clone https://github.com/yourusername/smartflow.git
cd smartflow
```

2. **Install dependencies**
```bash
flutter pub get
```

3. **Run code generation** (if using freezed/json_serializable)
```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

4. **Run the app**
```bash
# Debug mode
flutter run

# Release mode
flutter run --release
```

## 🎨 Customization

### Theme Colors

Edit `lib/core/theme.dart`:

```dart
static const primaryBlue = Color(0xFF2563EB);
static const secondaryTeal = Color(0xFF14B8A6);
static const accentPurple = Color(0xFF8B5CF6);
```

### Analytics Parameters

Edit `lib/core/constants.dart`:

```dart
static const int maxHistoricalDataPoints = 1000;
static const int predictionWindowMinutes = 30;
static const double highOccupancyThreshold = 0.8;
```

## 📊 Analytics Features

### Predictive Model

The app uses **linear regression** to predict future occupancy:

```dart
// Predicts occupancy 30 minutes ahead
final prediction = await analyticsService.predictOccupancy(
  currentCount: 150,
  maxCapacity: 200,
  minutesAhead: 30,
);

// Returns:
// - predicted_count: int
// - confidence: double (0.0 - 1.0)
// - trend: string
// - minutes_to_full: int
```

### Anomaly Detection

Statistical outlier detection using Z-scores:

```dart
// Detects anomalies with 2σ threshold
final anomalies = await analyticsService.detectAnomalies(
  threshold: 2.0,
);

// Returns list of anomalies with:
// - timestamp
// - count
// - z_score
// - type (spike/drop)
```

## 🔌 ESP32 Integration

### WebSocket Protocol

```json
{
  "current_count": 150,
  "max_capacity": 200,
  "flow_rate_ppm": 12.5,
  "status": "SAFE",
  "gate_mode": "AUTO",
  "device_name": "Main Entrance",
  "estimated_minutes_to_full": 45,
  "recommendation": "Normal operations",
  "gate_log": ["Entry: 14:30:15", "Exit: 14:30:20"],
  "wifi_rssi": -65
}
```

### Commands

```json
// Set capacity
{"type": "capacity", "value": 200}

// Gate control
{"cmd": "open_gate"}
{"cmd": "close_gate"}

// Reset counter
{"cmd": "reset_counter"}

// Heartbeat
{"ping": true}
```

## 🎓 For Computer Science Students

### Learning Opportunities

1. **State Management**: Riverpod patterns and best practices
2. **Database Design**: SQLite schema and query optimization
3. **Real-time Communication**: WebSocket implementation
4. **Machine Learning**: Linear regression and statistical analysis
5. **UI/UX Design**: Material Design 3 principles
6. **IoT Integration**: ESP32 communication protocols
7. **Data Visualization**: Chart implementation with FL Chart
8. **Performance Optimization**: Efficient data handling

### Code Quality

- ✅ Clean Architecture principles
- ✅ SOLID design patterns
- ✅ Comprehensive error handling
- ✅ Type-safe code with null safety
- ✅ Documented functions and classes
- ✅ Modular and maintainable structure

## 📦 Dependencies

### Core
- `flutter_riverpod` - State management
- `google_fonts` - Typography
- `hive` & `sqflite` - Data persistence

### UI/UX
- `fl_chart` - Charts and graphs
- `flutter_animate` - Animations
- `shimmer` - Loading effects

### Connectivity
- `web_socket_channel` - WebSocket
- `flutter_blue_plus` - Bluetooth LE
- `wifi_iot` - WiFi management

### Analytics
- `intl` - Date formatting
- `csv` - Data export
- `pdf` - Report generation

## 🚀 Future Enhancements

- [ ] Cloud synchronization
- [ ] Multi-location support
- [ ] Advanced ML models (LSTM, ARIMA)
- [ ] Push notifications
- [ ] User authentication
- [ ] Role-based access control
- [ ] API integration
- [ ] Web dashboard

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 👨‍💻 Author

Developed for computer science students to learn modern Flutter development, IoT integration, and data analytics.

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## 📞 Support

For issues and questions, please open an issue on GitHub.

---

<div align="center">

**SmartFlow v2.0** - Intelligent Monitoring. Predictive Analytics.

Made with ❤️ using Flutter

</div>
