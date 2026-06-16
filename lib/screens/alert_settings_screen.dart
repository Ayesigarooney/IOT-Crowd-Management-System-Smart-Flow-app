import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme.dart';
import '../services/arduino_cloud_service.dart';
import '../services/notification_service.dart';
import '../providers/occupancy_provider.dart';

class AlertSettingsScreen extends ConsumerStatefulWidget {
  const AlertSettingsScreen({super.key});

  @override
  ConsumerState<AlertSettingsScreen> createState() => _AlertSettingsScreenState();
}

class _AlertSettingsScreenState extends ConsumerState<AlertSettingsScreen> {
  double _highOccupancyThreshold = 0.8;
  double _criticalOccupancyThreshold = 0.95;
  double _highFlowRateThreshold = 50.0;
  bool _enableNotifications = true;
  bool _enableSound = true;
  bool _enableVibration = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _highOccupancyThreshold = prefs.getDouble('highOccupancyThreshold') ?? 0.8;
      _criticalOccupancyThreshold = prefs.getDouble('criticalOccupancyThreshold') ?? 0.95;
      _highFlowRateThreshold = prefs.getDouble('highFlowRateThreshold') ?? 50.0;
      _enableNotifications = prefs.getBool('enableNotifications') ?? true;
      _enableSound = prefs.getBool('enableSound') ?? true;
      _enableVibration = prefs.getBool('enableVibration') ?? true;
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('highOccupancyThreshold', _highOccupancyThreshold);
    await prefs.setDouble('criticalOccupancyThreshold', _criticalOccupancyThreshold);
    await prefs.setDouble('highFlowRateThreshold', _highFlowRateThreshold);
    await prefs.setBool('enableNotifications', _enableNotifications);
    await prefs.setBool('enableSound', _enableSound);
    await prefs.setBool('enableVibration', _enableVibration);

    // Send to ESP32
    final service = ref.read(websocketServiceProvider);
    service.sendCommand({
      "cmd": "set_thresholds",
      "high_occupancy": _highOccupancyThreshold,
      "critical_occupancy": _criticalOccupancyThreshold,
      "high_flow_rate": _highFlowRateThreshold,
    });

    // Reload notification service so new thresholds take effect immediately
    await NotificationService.instance.reloadPrefs();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Settings saved and sent to device'),
          backgroundColor: AppTheme.successGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('Alert Settings', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveSettings,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Occupancy Thresholds
            Text(
              'Occupancy Thresholds',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // High Occupancy
                    Row(
                      children: [
                        Icon(Icons.warning_amber, color: AppTheme.warningOrange),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'High Occupancy Warning',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${(_highOccupancyThreshold * 100).toInt()}% of capacity',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _highOccupancyThreshold,
                      min: 0.5,
                      max: 1.0,
                      divisions: 10,
                      label: '${(_highOccupancyThreshold * 100).toInt()}%',
                      activeColor: AppTheme.warningOrange,
                      onChanged: (value) {
                        setState(() => _highOccupancyThreshold = value);
                      },
                    ),

                    const Divider(height: 32),

                    // Critical Occupancy
                    Row(
                      children: [
                        Icon(Icons.error, color: AppTheme.errorRed),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Critical Occupancy Alert',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${(_criticalOccupancyThreshold * 100).toInt()}% of capacity',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _criticalOccupancyThreshold,
                      min: 0.8,
                      max: 1.0,
                      divisions: 10,
                      label: '${(_criticalOccupancyThreshold * 100).toInt()}%',
                      activeColor: AppTheme.errorRed,
                      onChanged: (value) {
                        setState(() => _criticalOccupancyThreshold = value);
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Flow Rate Threshold
            Text(
              'Flow Rate Threshold',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.speed, color: AppTheme.primaryBlue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'High Flow Rate Alert',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${_highFlowRateThreshold.toInt()} people per minute',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _highFlowRateThreshold,
                      min: 10,
                      max: 100,
                      divisions: 18,
                      label: '${_highFlowRateThreshold.toInt()} PPM',
                      activeColor: AppTheme.primaryBlue,
                      onChanged: (value) {
                        setState(() => _highFlowRateThreshold = value);
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Notification Settings
            Text(
              'Notification Settings',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),

            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: Text(
                      'Enable Notifications',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Receive push notifications for alerts',
                      style: GoogleFonts.inter(fontSize: 12),
                    ),
                    value: _enableNotifications,
                    activeColor: AppTheme.primaryBlue,
                    onChanged: (value) {
                      setState(() => _enableNotifications = value);
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: Text(
                      'Sound',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Play sound for notifications',
                      style: GoogleFonts.inter(fontSize: 12),
                    ),
                    value: _enableSound,
                    activeColor: AppTheme.primaryBlue,
                    onChanged: _enableNotifications
                        ? (value) {
                            setState(() => _enableSound = value);
                          }
                        : null,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: Text(
                      'Vibration',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Vibrate for notifications',
                      style: GoogleFonts.inter(fontSize: 12),
                    ),
                    value: _enableVibration,
                    activeColor: AppTheme.primaryBlue,
                    onChanged: _enableNotifications
                        ? (value) {
                            setState(() => _enableVibration = value);
                          }
                        : null,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Preview
            Text(
              'Alert Preview',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAlertPreview(
                      'High Occupancy',
                      'Occupancy at ${(_highOccupancyThreshold * 100).toInt()}%',
                      AppTheme.warningOrange,
                      Icons.warning_amber,
                    ),
                    const SizedBox(height: 12),
                    _buildAlertPreview(
                      'Critical',
                      'Occupancy at ${(_criticalOccupancyThreshold * 100).toInt()}%',
                      AppTheme.errorRed,
                      Icons.error,
                    ),
                    const SizedBox(height: 12),
                    _buildAlertPreview(
                      'High Flow Rate',
                      'Flow rate: ${_highFlowRateThreshold.toInt()} PPM',
                      AppTheme.primaryBlue,
                      Icons.speed,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Test notification button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await NotificationService.instance.checkAndNotify(
                    currentCount: (_highOccupancyThreshold * 100).toInt(),
                    maxCapacity:  100,
                    deviceName:   'Test Device',
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Test notification sent — check your notification tray'),
                        backgroundColor: AppTheme.primaryBlue,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Send Test Notification'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: AppTheme.primaryBlue),
                  foregroundColor: AppTheme.primaryBlue,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Test 1-minute voice alert button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await NotificationService.instance.testFullOneMinuteAlert(
                    'Test Device',
                    100,
                    100,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('🔊 Voice alert triggered — listen for announcement'),
                        backgroundColor: AppTheme.errorRed,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.record_voice_over_outlined),
                label: const Text('Test 1-Min Full Voice Alert'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: AppTheme.errorRed),
                  foregroundColor: AppTheme.errorRed,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saveSettings,
                icon: const Icon(Icons.save),
                label: const Text('Save Settings'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertPreview(String title, String message, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                Text(
                  message,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.grey[600],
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
