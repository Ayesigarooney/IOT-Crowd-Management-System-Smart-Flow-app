# SmartFlow Quick Reference Card

## 🚀 Build Commands

```bash
# Clean and build
flutter clean && flutter pub get && flutter run

# Release build
flutter build apk --release

# Check issues
flutter doctor -v
```

## 📁 Key Files

| File | Purpose |
|------|---------|
| `lib/main.dart` | App entry point |
| `lib/app.dart` | App configuration |
| `lib/core/theme.dart` | Colors & styling |
| `lib/core/constants.dart` | App settings |
| `lib/screens/dashboard_screen_new.dart` | Main dashboard |
| `lib/services/analytics_service.dart` | ML & statistics |
| `lib/services/database_service.dart` | Data storage |

## 🎨 Customization

### Colors (`lib/core/theme.dart`)
```dart
primaryBlue: #2563EB
secondaryTeal: #14B8A6
accentPurple: #8B5CF6
```

### Settings (`lib/core/constants.dart`)
```dart
appName: "SmartFlow"
maxHistoricalDataPoints: 1000
predictionWindowMinutes: 30
highOccupancyThreshold: 0.8
```

## 📱 Screens

| Screen | File | Purpose |
|--------|------|---------|
| Dashboard | `dashboard_screen_new.dart` | Main view |
| Analytics | `advanced_analytics_screen.dart` | Statistics |
| Alerts | `alerts_screen_new.dart` | Notifications |
| Settings | `settings_screen.dart` | Configuration |
| Onboarding | `onboarding_screen.dart` | Welcome |

## 🔧 Services

| Service | Purpose |
|---------|---------|
| `analytics_service.dart` | Predictions & stats |
| `database_service.dart` | SQLite operations |
| `arduino_cloud_service.dart` | WebSocket |
| `connection_service.dart` | BLE/WiFi |

## 📊 Features

- ✅ Real-time monitoring
- ✅ Predictive analytics
- ✅ Statistical analysis
- ✅ Anomaly detection
- ✅ Historical data
- ✅ Alert system
- ✅ Dark/Light themes
- ✅ Data export

## 🐛 Quick Fixes

| Problem | Solution |
|---------|----------|
| Build fails | `flutter clean && flutter pub get` |
| Hot reload broken | Restart app |
| Package errors | `flutter pub cache repair` |
| Gradle issues | `cd android && ./gradlew clean` |

## 📚 Documentation

- `README.md` - Full docs
- `QUICKSTART.md` - 5-min setup
- `FEATURES.md` - Feature list
- `BUILD_INSTRUCTIONS.md` - Build help
- `FINAL_STATUS.md` - Current status

## 🎯 Next Steps

1. ✅ Build: `flutter run`
2. 📸 Add logo: `assets/smartflow.png`
3. ⚙️ Configure ESP32 IP
4. 🧪 Test features
5. 🚀 Deploy

## 💡 Pro Tips

- Use `r` for hot reload
- Use `R` for hot restart
- Use `flutter logs` for debugging
- Use `--release` for production
- Test on real device

## 📞 Help

- Check `FINAL_STATUS.md` first
- Review error messages
- Run `flutter doctor -v`
- Clean and rebuild

---

**SmartFlow v2.0** - Ready to build! 🚀
