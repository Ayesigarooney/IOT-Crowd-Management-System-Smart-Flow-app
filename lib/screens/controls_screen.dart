import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../providers/occupancy_provider.dart';
import '../core/theme.dart';
import 'alert_settings_screen.dart';
import 'device_manager_screen.dart';

class ControlsScreen extends ConsumerStatefulWidget {
  const ControlsScreen({super.key});

  @override
  ConsumerState<ControlsScreen> createState() => _ControlsScreenState();
}

class _ControlsScreenState extends ConsumerState<ControlsScreen> {
  int _openDuration = 3; // seconds
  int _closeDuration = 5; // seconds

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(websocketServiceProvider);
    final isOnline = service.isConnected;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'Controls',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage gates and system settings',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 24),

              // Connection Status
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (isOnline ? AppTheme.successGreen : AppTheme.errorRed)
                              .withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isOnline ? Icons.check_circle : Icons.error,
                          color: isOnline ? AppTheme.successGreen : AppTheme.errorRed,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ESP32 Status',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isOnline ? 'Connected & Online' : 'Disconnected',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: isOnline ? AppTheme.successGreen : AppTheme.errorRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Gate Controls
              Text(
                'Gate Controls',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),

              // Open Gate
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lock_open, color: AppTheme.successGreen),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Open Gate',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Duration: $_openDuration seconds',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                Slider(
                                  value: _openDuration.toDouble(),
                                  min: 1,
                                  max: 30,
                                  divisions: 29,
                                  label: '$_openDuration sec',
                                  activeColor: AppTheme.successGreen,
                                  onChanged: (value) {
                                    setState(() => _openDuration = value.toInt());
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isOnline
                                  ? () => _openGate('entry')
                                  : null,
                              icon: const Icon(Icons.input),
                              label: const Text('Entry Gate'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.successGreen,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isOnline
                                  ? () => _openGate('exit')
                                  : null,
                              icon: const Icon(Icons.output),
                              label: const Text('Exit Gate'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.successGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Close Gate
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lock, color: AppTheme.errorRed),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Close Gate (Force)',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Force gate closed for a set duration',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Duration: $_closeDuration seconds',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                Slider(
                                  value: _closeDuration.toDouble(),
                                  min: 1,
                                  max: 60,
                                  divisions: 59,
                                  label: '$_closeDuration sec',
                                  activeColor: AppTheme.errorRed,
                                  onChanged: (value) {
                                    setState(() => _closeDuration = value.toInt());
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isOnline
                                  ? () => _closeGate('entry')
                                  : null,
                              icon: const Icon(Icons.input),
                              label: const Text('Entry Gate'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.errorRed,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isOnline
                                  ? () => _closeGate('exit')
                                  : null,
                              icon: const Icon(Icons.output),
                              label: const Text('Exit Gate'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.errorRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // System Controls
              Text(
                'System Controls',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),

              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.warningOrange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.refresh, color: AppTheme.warningOrange),
                      ),
                      title: Text(
                        'Reset Counter',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Reset occupancy count to zero',
                        style: GoogleFonts.inter(fontSize: 12),
                      ),
                      trailing: ElevatedButton(
                        onPressed: isOnline ? _resetCounter : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.warningOrange,
                        ),
                        child: const Text('Reset'),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.notifications, color: AppTheme.primaryBlue),
                      ),
                      title: Text(
                        'Alert Settings',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Configure alert thresholds',
                        style: GoogleFonts.inter(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AlertSettingsScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.secondaryTeal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.devices, color: AppTheme.secondaryTeal),
                      ),
                      title: Text(
                        'Device Manager',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Manage multiple devices',
                        style: GoogleFonts.inter(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DeviceManagerScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openGate(String gate) {
    final service = ref.read(websocketServiceProvider);
    service.sendCommand({
      "cmd": "open_gate",
      "gate": gate,
      "duration_ms": _openDuration * 1000,
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Opening $gate gate for $_openDuration seconds'),
        backgroundColor: AppTheme.successGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _closeGate(String gate) {
    final service = ref.read(websocketServiceProvider);
    service.sendCommand({
      "cmd": "close_gate",
      "gate": gate,
      "duration_ms": _closeDuration * 1000,
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Closing $gate gate for $_closeDuration seconds'),
        backgroundColor: AppTheme.errorRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _resetCounter() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset Counter', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: const Text('Are you sure you want to reset the occupancy counter to zero?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final service = ref.read(websocketServiceProvider);
              service.sendCommand({"cmd": "reset_counter"});
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Counter reset successfully'),
                  backgroundColor: AppTheme.successGreen,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.warningOrange),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}
