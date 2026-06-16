import 'dart:math';
import 'package:intl/intl.dart';
import '../models/occupancy_data.dart';
import '../services/database_service.dart';
import '../core/constants.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Data classes
// ─────────────────────────────────────────────────────────────────────────────

enum MessageRole { user, assistant }

class ChatMessage {
  final String text;
  final MessageRole role;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.role,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

// ─────────────────────────────────────────────────────────────────────────────
// AI Assistant Service  — fully offline, knowledge-base powered
// ─────────────────────────────────────────────────────────────────────────────

class AiAssistantService {
  AiAssistantService._();
  static final AiAssistantService instance = AiAssistantService._();

  final _db = DatabaseService.instance;

  // ── Entry point ────────────────────────────────────────────────────────────

  Future<String> respond({
    required String userMessage,
    required OccupancyData liveData,
    List<ChatMessage> history = const [],
  }) async {
    final q = userMessage.toLowerCase().trim();

    // ── Live occupancy queries ────────────────────────────────────────────
    if (_matches(q, ['current', 'now', 'right now', 'occupancy', 'count',
                      'how many', 'people', 'inside', 'present'])) {
      return _liveOccupancyReply(liveData);
    }

    if (_matches(q, ['full', 'capacity', 'max', 'maximum', 'limit'])) {
      return _capacityReply(liveData);
    }

    if (_matches(q, ['status', 'safe', 'warning', 'critical'])) {
      return _statusReply(liveData);
    }

    if (_matches(q, ['flow rate', 'ppm', 'flow', 'people per minute', 'rate'])) {
      return _flowRateReply(liveData);
    }

    if (_matches(q, ['gate', 'door', 'entry', 'exit', 'mode'])) {
      return _gateReply(liveData);
    }

    if (_matches(q, ['wifi', 'signal', 'rssi', 'connection', 'connected',
                      'online', 'offline', 'esp32', 'device'])) {
      return _connectionReply(liveData);
    }

    if (_matches(q, ['eta', 'time', 'when', 'full', 'minutes', 'estimated'])) {
      return _etaReply(liveData);
    }

    // ── Database / history queries ────────────────────────────────────────
    if (_matches(q, ['history', 'historical', 'past', 'previous', 'trend',
                      'record', 'log'])) {
      return await _historyReply();
    }

    if (_matches(q, ['alert', 'alerts', 'notification', 'warning', 'incident'])) {
      return await _alertsReply();
    }

    if (_matches(q, ['peak', 'busiest', 'highest', 'most', 'maximum count'])) {
      return await _peakReply();
    }

    if (_matches(q, ['average', 'avg', 'mean', 'typical', 'usually'])) {
      return await _averageReply();
    }

    if (_matches(q, ['today', "today's", 'this day'])) {
      return await _todayReply();
    }

    // ── Navigation / how-to questions ─────────────────────────────────────
    if (_matches(q, ['dashboard', 'home', 'main screen', 'overview'])) {
      return _navDashboard();
    }

    if (_matches(q, ['live monitor', 'live', 'real-time', 'realtime', 'chart',
                      'graph'])) {
      return _navLiveMonitor();
    }

    if (_matches(q, ['analytics', 'stats', 'statistics', 'report', 'analysis'])) {
      return _navAnalytics();
    }

    if (_matches(q, ['control', 'controls', 'open gate', 'close gate',
                      'reset', 'counter reset'])) {
      return _navControls();
    }

    if (_matches(q, ['setting', 'settings', 'configure', 'preference',
                      'threshold', 'notification setting'])) {
      return _navSettings();
    }

    if (_matches(q, ['bluetooth', 'ble', 'bt'])) {
      return _navBluetooth();
    }

    if (_matches(q, ['wifi scan', 'find device', 'scan', 'connect wifi'])) {
      return _navWifiScan();
    }

    // ── App info / getting started ─────────────────────────────────────────
    if (_matches(q, ['what is', 'what does', 'about', 'explain', 'describe',
                      'smartflow', 'app'])) {
      return _aboutApp();
    }

    if (_matches(q, ['get started', 'start', 'begin', 'setup', 'set up',
                      'first time', 'new user', 'how to use'])) {
      return _gettingStarted();
    }

    if (_matches(q, ['help', 'guide', 'tutorial', 'what can you', 'what can i',
                      'commands', 'options'])) {
      return _helpMenu();
    }

    if (_matches(q, ['hello', 'hi', 'hey', 'good morning', 'good afternoon',
                      'good evening', 'howdy', 'greetings'])) {
      return _greeting();
    }

    if (_matches(q, ['thank', 'thanks', 'thx', 'appreciate'])) {
      return "You're welcome! Let me know if there's anything else I can help with.";
    }

    // ── Troubleshooting ────────────────────────────────────────────────────
    if (_matches(q, ['not working', "doesn't work", 'broken', 'issue', 'problem',
                      'error', 'fix', 'trouble', 'can\'t connect'])) {
      return _troubleshoot(liveData);
    }

    if (_matches(q, ['recommendation', 'suggest', 'advice', 'what should',
                      'should i'])) {
      return _recommendation(liveData);
    }

    // ── Fallback ──────────────────────────────────────────────────────────
    return _fallback(q);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Live data replies
  // ─────────────────────────────────────────────────────────────────────────

  String _liveOccupancyReply(OccupancyData d) {
    final pct = d.maxCapacity > 0
        ? ((d.currentCount / d.maxCapacity) * 100).toStringAsFixed(1)
        : '—';
    final remaining = d.maxCapacity - d.currentCount;
    return '📊 **Current Occupancy**\n\n'
        '• People inside: **${d.currentCount}**\n'
        '• Maximum capacity: **${d.maxCapacity}**\n'
        '• Occupancy rate: **$pct%**\n'
        '• Remaining space: **${remaining > 0 ? remaining : 0}**\n'
        '• Status: **${d.status}**\n\n'
        '${_occupancyTip(d)}';
  }

  String _capacityReply(OccupancyData d) {
    if (d.currentCount >= d.maxCapacity && d.maxCapacity > 0) {
      return '🚫 **Capacity Status: FULL**\n\n'
          'The venue is at maximum capacity (${d.maxCapacity} people).\n\n'
          'To update the capacity limit, go to **Dashboard → MAX CAPACITY** and enter a new value, then tap "Update Capacity".';
    }
    return '📏 **Capacity Info**\n\n'
        '• Set capacity: **${d.maxCapacity}**\n'
        '• Currently used: **${d.currentCount}** (${d.maxCapacity > 0 ? ((d.currentCount / d.maxCapacity) * 100).toStringAsFixed(0) : 0}%)\n'
        '• Free slots: **${d.maxCapacity - d.currentCount}**\n\n'
        'You can change the max capacity from the **Dashboard** tab.';
  }

  String _statusReply(OccupancyData d) {
    final emoji = {'SAFE': '✅', 'WARNING': '⚠️', 'FULL': '🚫', 'CRITICAL': '🔴', 'OFFLINE': '🔌'}[d.status.toUpperCase()] ?? '❓';
    final desc = {
      'SAFE': 'Occupancy is within safe limits. No action needed.',
      'WARNING': 'Occupancy is high (≥80%). Monitor closely and prepare for capacity management.',
      'FULL': 'Maximum capacity reached. Entry should be restricted immediately.',
      'CRITICAL': 'Critical occupancy level. Immediate action required.',
      'OFFLINE': 'The ESP32 device is not connected. Check your WiFi or Bluetooth connection.',
    }[d.status.toUpperCase()] ?? 'Status unknown.';

    return '$emoji **Status: ${d.status}**\n\n$desc\n\n'
        'Current count: ${d.currentCount} / ${d.maxCapacity}';
  }

  String _flowRateReply(OccupancyData d) {
    final rate = d.flowRatePpm;
    String level;
    if (rate < 5) level = 'Very low — venue is quiet.';
    else if (rate < 20) level = 'Normal — steady flow.';
    else if (rate < 50) level = 'High — busy period.';
    else level = 'Very high — crowd surge detected.';

    return '⚡ **Flow Rate**\n\n'
        '• Current rate: **${rate.toStringAsFixed(1)} PPM** (people per minute)\n'
        '• Assessment: $level\n\n'
        'Flow rate measures how quickly people are entering/exiting the venue.';
  }

  String _gateReply(OccupancyData d) {
    return '🚪 **Gate Status**\n\n'
        '• Mode: **${d.gateMode}**\n\n'
        'Gate modes:\n'
        '  - **AUTO**: Gate responds automatically based on occupancy\n'
        '  - **OPEN**: Manually held open\n'
        '  - **CLOSED**: Manually held closed\n\n'
        'Control gates from the **Controls** tab (4th tab). You can open/close entry and exit gates with a custom duration.\n\n'
        'Recent gate log:\n${d.gateLog.take(3).map((e) => '  • $e').join('\n')}';
  }

  String _connectionReply(OccupancyData d) {
    final rssi = d.wifiRssi;
    String signalStr = rssi != null
        ? (rssi > -60 ? 'Strong ($rssi dBm)' : rssi > -75 ? 'Fair ($rssi dBm)' : 'Weak ($rssi dBm)')
        : 'Not available';

    return '📡 **Connection Info**\n\n'
        '• Device: **${d.deviceName}**\n'
        '• WiFi signal: **$signalStr**\n'
        '• ESP32 IP: **${_getEsp32Ip()}**\n\n'
        '**To connect:**\n'
        '  1. Go to **Dashboard** → tap **WiFi** to scan for the ESP32\n'
        '  2. Or tap **Bluetooth** to connect via BLE\n'
        '  3. The app reconnects automatically when the device is found';
  }

  String _etaReply(OccupancyData d) {
    if (d.estimatedMinutesToFull <= 0) {
      return '⏱ **ETA to Full**\n\nCannot estimate right now — either the venue is already full, or flow rate is too low to calculate a meaningful ETA.';
    }
    return '⏱ **Estimated Time to Full Capacity**\n\n'
        '• ETA: **${d.estimatedMinutesToFull} minute${d.estimatedMinutesToFull == 1 ? '' : 's'}**\n\n'
        'Based on the current flow rate of ${d.flowRatePpm.toStringAsFixed(1)} PPM and ${d.maxCapacity - d.currentCount} remaining spaces.\n\n'
        'Consider starting crowd management measures now.';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Database-backed replies
  // ─────────────────────────────────────────────────────────────────────────

  Future<String> _historyReply() async {
    try {
      final records = await _db.getOccupancyHistory(limit: 5);
      if (records.isEmpty) {
        return '📂 **Historical Data**\n\nNo history recorded yet. Data is logged automatically as occupancy updates arrive from the ESP32.';
      }
      final fmt = DateFormat('MMM d, HH:mm');
      final rows = records.map((r) {
        final ts = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int);
        return '  • ${fmt.format(ts)} — ${r['current_count']}/${r['max_capacity']} (${r['status']})';
      }).join('\n');

      return '📂 **Recent History** (last ${records.length} records)\n\n$rows\n\n'
          'Full analytics and trends are in the **Stats** tab.';
    } catch (_) {
      return '📂 Unable to load history right now. Try again in a moment.';
    }
  }

  Future<String> _alertsReply() async {
    try {
      final alerts = await _db.getAlerts(limit: 5);
      if (alerts.isEmpty) {
        return '🔔 **Alerts**\n\nNo alerts have been recorded yet. Alerts are generated automatically when occupancy thresholds are breached.\n\nView and manage alerts in the **Alerts** tab (bell icon).';
      }
      final fmt = DateFormat('MMM d, HH:mm');
      final rows = alerts.map((a) {
        final ts = DateTime.fromMillisecondsSinceEpoch(a['timestamp'] as int);
        return '  • [${(a['level'] as String).toUpperCase()}] ${fmt.format(ts)} — ${a['message']}';
      }).join('\n');

      final unacked = alerts.where((a) => (a['acknowledged'] as int) == 0).length;
      return '🔔 **Recent Alerts** ($unacked unacknowledged)\n\n$rows\n\n'
          'Tap an alert in the **Alerts** tab to acknowledge it.';
    } catch (_) {
      return '🔔 Unable to load alerts right now.';
    }
  }

  Future<String> _peakReply() async {
    try {
      final today = DateTime.now();
      final analytics = await _db.getDailyAnalytics(today);
      final peak = analytics['peak_occupancy'];
      if (peak == null) {
        return '📈 **Peak Occupancy**\n\nNo data recorded for today yet.';
      }
      return '📈 **Peak Occupancy Today**\n\n'
          '• Peak count: **$peak people**\n'
          '• Data points recorded: **${analytics['data_points']}**\n\n'
          'Full hourly breakdowns are available in the **Stats** tab.';
    } catch (_) {
      return '📈 Unable to calculate peak right now.';
    }
  }

  Future<String> _averageReply() async {
    try {
      final today = DateTime.now();
      final analytics = await _db.getDailyAnalytics(today);
      final avg = analytics['average_occupancy'];
      if (avg == null) {
        return '📊 **Average Occupancy**\n\nNo data recorded for today yet.';
      }
      final avgStr = (avg as double).toStringAsFixed(1);
      return '📊 **Average Occupancy Today**\n\n'
          '• Average: **$avgStr people**\n'
          '• Peak: **${analytics['peak_occupancy']}**\n'
          '• Data points: **${analytics['data_points']}**\n\n'
          'Check the **Stats** tab for hourly distributions and trend charts.';
    } catch (_) {
      return '📊 Unable to calculate average right now.';
    }
  }

  Future<String> _todayReply() async {
    try {
      final today = DateTime.now();
      final analytics = await _db.getDailyAnalytics(today);
      final fmt = DateFormat('EEEE, MMMM d');

      if (analytics['data_points'] == null || (analytics['data_points'] as int?) == 0) {
        return "📅 **Today — ${fmt.format(today)}**\n\nNo data recorded yet for today.";
      }

      return "📅 **Today — ${fmt.format(today)}**\n\n"
          '• Peak occupancy: **${analytics['peak_occupancy']}**\n'
          '• Average occupancy: **${(analytics['average_occupancy'] as double).toStringAsFixed(1)}**\n'
          '• Readings recorded: **${analytics['data_points']}**\n\n'
          'For detailed hourly charts, open the **Stats** tab.';
    } catch (_) {
      return "📅 Unable to load today's summary right now.";
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Navigation replies
  // ─────────────────────────────────────────────────────────────────────────

  String _navDashboard() =>
      '🏠 **Dashboard (Tab 1)**\n\n'
      'Your main overview screen. It shows:\n'
      '  • Live occupancy count and percentage\n'
      '  • System online/offline status\n'
      '  • Flow rate, gate mode, and ETA to full\n'
      '  • The capacity alert LCD card\n'
      '  • A capacity input to update max people allowed\n'
      '  • Quick connect buttons for WiFi and Bluetooth\n\n'
      'Tap the **Home** icon in the bottom nav to get here.';

  String _navLiveMonitor() =>
      '📺 **Live Monitor (Tab 2)**\n\n'
      'Shows a real-time line chart of the flow rate (PPM) over time:\n'
      '  • Green line = current flow\n'
      '  • Red dashed line = your max capacity limit\n'
      '  • Updates every few seconds as data arrives\n\n'
      'Tap **Live** in the bottom nav bar.';

  String _navAnalytics() =>
      '📊 **Stats / Analytics (Tab 3)**\n\n'
      'Detailed historical analysis:\n'
      '  • Daily peak and average occupancy\n'
      '  • Hourly distribution charts\n'
      '  • Predictive analytics (30-min forecast)\n'
      '  • Export options for CSV/PDF reports\n\n'
      'Tap **Stats** in the bottom nav bar.';

  String _navControls() =>
      '🎛 **Controls (Tab 4)**\n\n'
      'Manual control panel:\n'
      '  • **Open Gate** — open entry or exit gate for a set duration (1–30 sec)\n'
      '  • **Close Gate (Force)** — hold a gate closed for 1–60 sec\n'
      '  • **Reset Counter** — reset the occupancy count to zero\n'
      '  • **Alert Settings** — configure notification thresholds\n'
      '  • **Device Manager** — manage multiple ESP32 devices\n\n'
      'Tap **Control** in the bottom nav bar.';

  String _navSettings() =>
      '⚙️ **Settings (Tab 6)**\n\n'
      'App configuration:\n'
      '  • **Theme** — switch between Light / Dark / System\n'
      '  • **Data** — view storage info or clear all historical data\n'
      '  • **Thresholds** — occupancy warning levels (also in Controls → Alert Settings)\n'
      '  • **Connection** — view/edit the ESP32 IP address\n\n'
      'Tap **Settings** (gear icon) in the bottom nav bar.';

  String _navBluetooth() =>
      '📶 **Bluetooth Connection**\n\n'
      'To connect via Bluetooth (BLE):\n'
      '  1. Go to **Dashboard** → tap the **Bluetooth** button\n'
      '  2. The app scans for SmartFlow BLE devices\n'
      '  3. Tap your ESP32 in the list to connect\n'
      '  4. Once connected, live data streams automatically\n\n'
      'Make sure Bluetooth is enabled on your phone and the ESP32 is powered on.';

  String _navWifiScan() =>
      '📡 **WiFi Connection**\n\n'
      'To connect via WiFi:\n'
      '  1. Go to **Dashboard** → tap the **WiFi** button\n'
      '  2. The app scans your network for the ESP32\n'
      '  3. Tap the discovered IP to connect\n'
      '  4. The app saves the IP and reconnects automatically in future\n\n'
      'Make sure your phone is on the same WiFi network as the ESP32.';

  // ─────────────────────────────────────────────────────────────────────────
  // App info replies
  // ─────────────────────────────────────────────────────────────────────────

  String _aboutApp() =>
      '🌐 **About SmartFlow**\n\n'
      'SmartFlow is an intelligent crowd monitoring system that connects to an ESP32 microcontroller to track real-time occupancy in a venue.\n\n'
      '**Key features:**\n'
      '  • Real-time occupancy tracking\n'
      '  • WiFi (WebSocket) and Bluetooth (BLE) connectivity\n'
      '  • Push notifications and voice alerts at capacity thresholds\n'
      '  • Predictive analytics (30-min forecast)\n'
      '  • Historical data storage and export\n'
      '  • Gate control (open/close remotely)\n'
      '  • Multi-device support\n\n'
      'Ask me anything about how to use the app!';

  String _gettingStarted() =>
      '🚀 **Getting Started with SmartFlow**\n\n'
      '**Step 1 — Connect your device**\n'
      'Open the Dashboard and tap WiFi or Bluetooth to find your ESP32.\n\n'
      '**Step 2 — Set max capacity**\n'
      'On the Dashboard, scroll to "Capacity Settings", enter your venue limit and tap "Update Capacity".\n\n'
      '**Step 3 — Set alert thresholds**\n'
      'Go to Controls → Alert Settings to configure at what % occupancy you get notified.\n\n'
      '**Step 4 — Monitor live**\n'
      'Watch the Dashboard and Live Monitor tab for real-time data.\n\n'
      '**Step 5 — Review analytics**\n'
      'Open the Stats tab for historical trends and daily reports.\n\n'
      'Ask me anything specific and I\'ll walk you through it!';

  String _helpMenu() =>
      '🤖 **SmartFlow AI Assistant**\n\n'
      'Here\'s what I can help with:\n\n'
      '📊 **Live Data**\n'
      '  • "What is the current occupancy?"\n'
      '  • "Is the venue full?"\n'
      '  • "What is the flow rate?"\n'
      '  • "What is the ETA to full?"\n\n'
      '📂 **History & Analytics**\n'
      '  • "Show me today\'s summary"\n'
      '  • "What was the peak today?"\n'
      '  • "Show recent alerts"\n'
      '  • "Show occupancy history"\n\n'
      '🗺 **Navigation**\n'
      '  • "How do I open the gate?"\n'
      '  • "Where are the settings?"\n'
      '  • "How do I connect via Bluetooth?"\n\n'
      '🛠 **Troubleshooting**\n'
      '  • "The app is not connecting"\n'
      '  • "What should I do when it\'s full?"\n\n'
      'Just ask naturally — I understand plain English!';

  String _greeting() {
    final hour = DateTime.now().hour;
    final timeGreeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
    return '$timeGreeting! 👋 I\'m the SmartFlow AI Assistant.\n\n'
        'I can help you:\n'
        '  • Check live occupancy data\n'
        '  • Navigate the app\n'
        '  • Review historical stats and alerts\n'
        '  • Troubleshoot connection issues\n\n'
        'What would you like to know?';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Troubleshooting & recommendations
  // ─────────────────────────────────────────────────────────────────────────

  String _troubleshoot(OccupancyData d) {
    if (d.status == 'OFFLINE') {
      return '🔧 **Troubleshooting — Device Offline**\n\n'
          '1. Make sure the ESP32 is powered on\n'
          '2. Check that your phone is on the same WiFi as the ESP32\n'
          '3. Go to **Dashboard** → tap **WiFi** to scan for the device\n'
          '4. If WiFi fails, try **Bluetooth** connection instead\n'
          '5. If the IP changed, a fresh WiFi scan will update it automatically\n'
          '6. Check the ESP32 serial monitor for error messages\n\n'
          'The app retries automatically with exponential back-off (3s → 5s → 8s...).';
    }
    return '🔧 **Troubleshooting**\n\n'
        'Your device appears connected (status: ${d.status}).\n\n'
        'Common issues:\n'
        '  • **Notifications not working** → Controls → Alert Settings → enable notifications\n'
        '  • **Wrong capacity** → Dashboard → update the max capacity field\n'
        '  • **Gate not responding** → check connection and try resetting from Controls tab\n'
        '  • **Data not updating** → pull down to refresh or check WiFi signal\n\n'
        'WiFi signal: ${d.wifiRssi != null ? '${d.wifiRssi} dBm' : 'unavailable'}';
  }

  String _recommendation(OccupancyData d) {
    if (d.status == 'OFFLINE') {
      return '💡 **Recommendation**\n\nDevice is offline. Connect via WiFi or Bluetooth first to get live recommendations.';
    }
    if (d.currentCount >= d.maxCapacity) {
      return '💡 **Recommendation**\n\n🚫 Venue is FULL.\n\n'
          '  1. Stop new entries at the gate immediately\n'
          '  2. Use Controls → Close Entry Gate\n'
          '  3. Monitor exits — re-open when occupancy drops\n'
          '  4. Consider sending staff to manage the queue outside';
    }
    final rate = d.maxCapacity > 0 ? d.currentCount / d.maxCapacity : 0.0;
    if (rate >= 0.9) {
      return '💡 **Recommendation**\n\n⚠️ Near capacity (${(rate * 100).toStringAsFixed(0)}%).\n\n'
          '  1. Alert staff to prepare for capacity management\n'
          '  2. Slow entry if flow rate is high\n'
          '  3. ETA to full: ${d.estimatedMinutesToFull > 0 ? '${d.estimatedMinutesToFull} min' : 'unknown'}\n'
          '  4. Monitor the Live Monitor tab for flow trends';
    }
    if (rate >= 0.8) {
      return '💡 **Recommendation**\n\n📣 High occupancy (${(rate * 100).toStringAsFixed(0)}%).\n\n'
          '  1. Increase monitoring frequency\n'
          '  2. Ensure exit routes are clear\n'
          '  3. ${d.estimatedMinutesToFull > 0 ? 'Full in approx ${d.estimatedMinutesToFull} minutes' : 'Keep watching the flow rate'}';
    }
    return '💡 **Recommendation**\n\n✅ Occupancy is normal (${(rate * 100).toStringAsFixed(0)}%). '
        'No action needed. Continue monitoring.';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────────────────

  String _occupancyTip(OccupancyData d) {
    if (d.status == 'FULL') return '🚫 Entry should be restricted now.';
    if (d.status == 'WARNING') return '⚠️ Approaching capacity — prepare for crowd management.';
    if (d.status == 'OFFLINE') return '🔌 Device is offline — data may be stale.';
    return '✅ Occupancy is within safe limits.';
  }

  String _fallback(String q) {
    final suggestions = [
      '"What is the current occupancy?"',
      '"Is the venue full?"',
      '"Show today\'s summary"',
      '"How do I connect via WiFi?"',
      '"How do I open the gate?"',
      '"Show recent alerts"',
      '"Help"',
    ];
    final rng = Random();
    final s1 = suggestions[rng.nextInt(suggestions.length)];
    final s2 = suggestions[rng.nextInt(suggestions.length)];

    return "I'm not sure I understood that. Here are some things you can ask me:\n\n"
        "  • $s1\n  • $s2\n\nOr type **\"help\"** to see the full list of topics I can assist with.";
  }

  bool _matches(String query, List<String> keywords) =>
      keywords.any((k) => query.contains(k));

  String _getEsp32Ip() {
    return AppConstants.esp32Ip;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Suggested questions shown to user
// ─────────────────────────────────────────────────────────────────────────────

const List<String> kSuggestedQuestions = [
  'What is the current occupancy?',
  'Is the venue full?',
  'Show today\'s summary',
  'What was the peak today?',
  'How do I connect via WiFi?',
  'How do I open the gate?',
  'Show recent alerts',
  'What is the flow rate?',
  'How do I get started?',
  'What should I do when it\'s full?',
];
