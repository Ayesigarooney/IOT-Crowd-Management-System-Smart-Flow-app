import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final List<Map<String, dynamic>> _alerts = [];
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  @override
  void initState() {
    super.initState();
    _initNotifications();
    _connectWebSocket();
  }

  // ================= NOTIFICATIONS INIT =================
  void _initNotifications() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    await _notifications.initialize(settings);
  }

  // ================= LOCAL PUSH NOTIFICATION =================
  Future<void> _showNotification(String title, String body) async {
    const androidDetails = AndroidNotificationDetails(
      'alerts_channel',
      'Alerts',
      importance: Importance.max,
      priority: Priority.high,
    );

    const details = NotificationDetails(android: androidDetails);

    await _notifications.show(
      0,
      title,
      body,
      details,
    );
  }

  // ================= WEBSOCKET (ESP32 ALERT STREAM) =================
  void _connectWebSocket() {
    try {
      _channel = WebSocketChannel.connect(
        Uri.parse("ws://YOUR_ESP32_IP/ws"), // CHANGE THIS
      );

      _subscription = _channel!.stream.listen((message) {
        final data = jsonDecode(message);

        final alert = {
          "title": data["type"] ?? "ALERT",
          "message": data["message"] ?? "No details",
          "time": "Now",
          "color": _getColor(data["level"]),
          "icon": _getIcon(data["type"]),
        };

        setState(() {
          _alerts.insert(0, alert);
        });

        // 🔔 PUSH NOTIFICATION
        _showNotification(alert["title"], alert["message"]);
      });
    } catch (e) {
      debugPrint("WebSocket error: $e");
    }
  }

  Color _getColor(String? level) {
    switch (level) {
      case "critical":
        return Colors.red;
      case "warning":
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  IconData _getIcon(String? type) {
    switch (type) {
      case "FULL":
        return Icons.warning;
      case "HIGH_FLOW":
        return Icons.trending_up;
      case "SENSOR":
        return Icons.sensors;
      default:
        return Icons.notifications;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),

      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        elevation: 0,
        title: const Text(
          "Alerts Center",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: _alerts.isEmpty
          ? const Center(
              child: Text(
                "Waiting for ESP32 alerts...",
                style: TextStyle(color: Colors.grey),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _alerts.length,
              itemBuilder: (context, index) {
                final alert = _alerts[index];

                return Dismissible(
                  key: UniqueKey(),

                  // 🧹 SWIPE TO DELETE
                  onDismissed: (_) {
                    setState(() {
                      _alerts.removeAt(index);
                    });
                  },

                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: Colors.red,
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),

                  child: _alertCard(
                    title: alert["title"],
                    message: alert["message"],
                    time: alert["time"],
                    color: alert["color"],
                    icon: alert["icon"],
                  ),
                );
              },
            ),
    );
  }

  // ================= ALERT CARD =================
  Widget _alertCard({
    required String title,
    required String message,
    required String time,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(color: Colors.grey.shade400),
                ),
                const SizedBox(height: 6),
                Text(
                  time,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}