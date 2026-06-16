import 'dart:async';
import 'dart:io';
import 'dart:ui' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_service.dart';

/// Notification IDs — one per alert type so Android replaces rather than stacks.
class _NId {
  static const int highOccupancy = 1001;
  static const int critical      = 1002;
  static const int full          = 1003;
  static const int fullOneMinute = 1004; // 1-minute sustained full alert
}

/// SmartFlow push / local notification service.
///
/// Fires a system-tray notification when:
///   • Occupancy crosses the "high" threshold (default 80 %)
///   • Occupancy crosses the "critical" threshold (default 95 %)
///   • Venue is at 100 % capacity (FULL)
///   • Venue has been FULL for 1 continuous minute → voice + notification
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final FlutterTts _tts = FlutterTts();

  bool _initialized    = false;
  bool _ttsInitialized = false;

  // ── Threshold state (loaded from SharedPreferences) ──────────────────────
  double _highThreshold     = 0.80;
  double _criticalThreshold = 0.95;
  bool   _enabled           = true;

  // ── De-bounce flags ───────────────────────────────────────────────────────
  bool _highFired          = false;
  bool _criticalFired      = false;
  bool _fullFired          = false;
  bool _fullOneMinuteFired = false;

  // ── 1-minute full timer ───────────────────────────────────────────────────
  DateTime? _fullSince;       // when venue first became full
  Timer?    _fullMinuteTimer; // fires after 60 seconds of sustained full

  /// Exposed so the UI can show a live countdown.
  DateTime? get fullSince => _fullSince;

  // ── Android notification channel definitions ──────────────────────────────
  static const _channelWarning = AndroidNotificationChannel(
    'smartflow_warning',
    'SmartFlow Warnings',
    description: 'High occupancy threshold alerts',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static const _channelCritical = AndroidNotificationChannel(
    'smartflow_critical',
    'SmartFlow Critical Alerts',
    description: 'Critical occupancy and venue-full alerts',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    enableLights: true,
    ledColor: Color.fromARGB(255, 255, 0, 0),
  );

  static const _channelVoice = AndroidNotificationChannel(
    'smartflow_voice',
    'SmartFlow Voice Alerts',
    description: 'Sustained full-capacity voice announcements',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    enableLights: true,
    ledColor: Color.fromARGB(255, 255, 0, 0),
  );

  // ── Initialise ────────────────────────────────────────────────────────────

  Future<void> init() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS:     darwinSettings,
      macOS:   darwinSettings,
    );

    await _plugin.initialize(initSettings);

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channelWarning);
      await androidPlugin?.createNotificationChannel(_channelCritical);
      await androidPlugin?.createNotificationChannel(_channelVoice);
      await androidPlugin?.requestNotificationsPermission();
    }

    await _initTts();

    _initialized = true;
    await _loadPrefs();
  }

  // ── TTS initialisation ────────────────────────────────────────────────────

  Future<void> _initTts() async {
    if (_ttsInitialized) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45); // slightly slower for clarity
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _ttsInitialized = true;
    } catch (_) {
      // TTS unavailable on this device — silent fallback
    }
  }

  /// Speaks [text] aloud using the device TTS engine.
  Future<void> _speak(String text) async {
    if (!_ttsInitialized) await _initTts();
    if (!_enabled) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

  // ── Load user preferences ─────────────────────────────────────────────────

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _highThreshold     = prefs.getDouble('highOccupancyThreshold')     ?? 0.80;
    _criticalThreshold = prefs.getDouble('criticalOccupancyThreshold') ?? 0.95;
    _enabled           = prefs.getBool('enableNotifications')          ?? true;
  }

  Future<void> reloadPrefs() => _loadPrefs();

  // ── Main check — called on every occupancy update ─────────────────────────

  Future<void> checkAndNotify({
    required int    currentCount,
    required int    maxCapacity,
    required String deviceName,
  }) async {
    if (!_initialized) await init();
    if (!_enabled || maxCapacity <= 0) return;

    final rate = currentCount / maxCapacity;

    // ── FULL (100 %) ──────────────────────────────────────────────────────
    if (currentCount >= maxCapacity) {

      // Immediate FULL notification (fires once per full event)
      if (!_fullFired) {
        _fullFired = true;
        await _showNotification(
          id:         _NId.full,
          channelId:  _channelCritical.id,
          title:      '🚫 Venue Full — $deviceName',
          body:       'Maximum capacity reached ($maxCapacity people). Entry is now restricted.',
          importance: Importance.max,
          priority:   Priority.max,
          color:      const Color.fromARGB(255, 220, 38, 38),
        );
        await DatabaseService.instance.insertAlert(
          'critical',
          '🚫 Venue Full ($deviceName): Maximum capacity reached ($maxCapacity people). Entry is restricted.',
        );
      }

      // Start the 1-minute sustained-full timer (only once per full event)
      if (_fullSince == null) {
        _fullSince = DateTime.now();
        _fullOneMinuteFired = false;
        _fullMinuteTimer?.cancel();
        _fullMinuteTimer = Timer(const Duration(minutes: 1), () {
          _onFullForOneMinute(currentCount, maxCapacity, deviceName);
        });
      }

      _criticalFired = true;
      _highFired     = true;
      return;
    }

    // ── Venue is no longer full — reset full timers ───────────────────────
    if (_fullFired && currentCount < maxCapacity) {
      _fullFired          = false;
      _fullOneMinuteFired = false;
      _fullSince          = null;
      _fullMinuteTimer?.cancel();
      _fullMinuteTimer = null;
    }

    // ── CRITICAL ──────────────────────────────────────────────────────────
    if (rate >= _criticalThreshold) {
      if (!_criticalFired) {
        _criticalFired = true;
        final pct = (rate * 100).toStringAsFixed(0);
        await _showNotification(
          id:         _NId.critical,
          channelId:  _channelCritical.id,
          title:      '🚨 Critical Occupancy — $deviceName',
          body:       'Occupancy at $pct% ($currentCount/$maxCapacity). Immediate action required.',
          importance: Importance.max,
          priority:   Priority.max,
          color:      const Color.fromARGB(255, 220, 38, 38),
        );
        await DatabaseService.instance.insertAlert(
          'critical',
          '🚨 Critical Occupancy ($deviceName): Occupancy at $pct% ($currentCount/$maxCapacity). Immediate action required.',
        );
      }
      _highFired = true;
      return;
    }

    if (_criticalFired && rate < _criticalThreshold) _criticalFired = false;

    // ── HIGH OCCUPANCY ────────────────────────────────────────────────────
    if (rate >= _highThreshold) {
      if (!_highFired) {
        _highFired = true;
        final pct = (rate * 100).toStringAsFixed(0);
        await _showNotification(
          id:         _NId.highOccupancy,
          channelId:  _channelWarning.id,
          title:      '⚠️ High Occupancy — $deviceName',
          body:       'Occupancy at $pct% ($currentCount/$maxCapacity). Monitor closely.',
          importance: Importance.high,
          priority:   Priority.high,
          color:      const Color.fromARGB(255, 245, 158, 11),
        );
        await DatabaseService.instance.insertAlert(
          'warning',
          '⚠️ High Occupancy ($deviceName): Occupancy at $pct% ($currentCount/$maxCapacity). Monitor closely.',
        );
      }
      return;
    }

    if (_highFired && rate < _highThreshold) _highFired = false;
  }

  // ── 1-minute sustained full handler ──────────────────────────────────────

  Future<void> _onFullForOneMinute(
      int count, int max, String deviceName) async {
    if (_fullOneMinuteFired) return;
    _fullOneMinuteFired = true;

    // 1. System tray notification
    const title = '🔴 Venue Still Full — Action Required';
    final body  =
        '$deviceName has been at maximum capacity ($max people) '
        'for over 1 minute. Please free up space immediately.';

    await _showNotification(
      id:         _NId.fullOneMinute,
      channelId:  _channelVoice.id,
      title:      title,
      body:       body,
      importance: Importance.max,
      priority:   Priority.max,
      color:      const Color.fromARGB(255, 185, 28, 28),
    );
    await DatabaseService.instance.insertAlert(
      'critical',
      '🔴 Venue Still Full ($deviceName): Maximum capacity sustained for over 1 minute. Count: $count/$max.',
    );

    // 2. Voice announcement
    final voiceText =
        'Attention. $deviceName has been at full capacity for over one minute. '
        'Please free up space immediately. '
        'Current count: $count out of $max.';
    await _speak(voiceText);
  }

  /// Manually trigger the voice + notification (called by ArduinoCloudService
  /// when a FULL_1MIN alert packet arrives from the ESP32).
  Future<void> triggerFullOneMinuteAlert({
    required String deviceName,
    required int    currentCount,
    required int    maxCapacity,
  }) async {
    if (!_initialized) await init();
    await _onFullForOneMinute(currentCount, maxCapacity, deviceName);
  }

  /// Test helper — fires the 1-minute alert immediately.
  Future<void> testFullOneMinuteAlert(
      String deviceName, int count, int max) async {
    if (!_initialized) await init();
    await _onFullForOneMinute(count, max, deviceName);
  }

  // ── Internal show helper ──────────────────────────────────────────────────

  Future<void> _showNotification({
    required int        id,
    required String     channelId,
    required String     title,
    required String     body,
    required Importance importance,
    required Priority   priority,
    Color? color,
  }) async {
    String channelName;
    if (channelId == _channelCritical.id)
      channelName = _channelCritical.name;
    else if (channelId == _channelVoice.id)
      channelName = _channelVoice.name;
    else
      channelName = _channelWarning.name;

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      importance:       importance,
      priority:         priority,
      color:            color,
      icon:             '@mipmap/launcher_icon',
      styleInformation: BigTextStyleInformation(body),
      autoCancel:       true,
      groupKey:         'com.smartflow.app.OCCUPANCY',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS:     iosDetails,
      macOS:   const DarwinNotificationDetails(),
    );

    await _plugin.show(id, title, body, details);
  }

  // ── Cancel helpers ────────────────────────────────────────────────────────

  Future<void> cancelAll() async {
    _fullMinuteTimer?.cancel();
    _fullMinuteTimer    = null;
    _fullSince          = null;
    await _plugin.cancelAll();
    _highFired = _criticalFired = _fullFired = _fullOneMinuteFired = false;
  }

  Future<void> cancelOccupancyNotifications() async {
    await _plugin.cancel(_NId.highOccupancy);
    await _plugin.cancel(_NId.critical);
    await _plugin.cancel(_NId.full);
    await _plugin.cancel(_NId.fullOneMinute);
  }

  void dispose() {
    _fullMinuteTimer?.cancel();
    _tts.stop();
  }
}
