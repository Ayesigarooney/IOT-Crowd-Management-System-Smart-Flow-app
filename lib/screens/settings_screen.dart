import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../core/app_state.dart';
import '../services/database_service.dart';
import '../providers/occupancy_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _dbService = DatabaseService.instance;
  String _appVersion = '';
  bool _simulationEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
    _loadSimulationSettings();
  }

  Future<void> _loadSimulationSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _simulationEnabled = prefs.getBool('enable_simulation') ?? true;
    });
  }

  Future<void> _loadAppInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    setState(() {
      _appVersion = '${packageInfo.version}+${packageInfo.buildNumber}';
    });
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Clear All Data', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: Text(
          'This will delete all historical data, alerts, and analytics. This action cannot be undone.',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _dbService.clearAllData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('All data cleared successfully'),
            backgroundColor: AppTheme.successGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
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
                'Settings',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Customize your experience',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 24),

              // Appearance Section
              _buildSectionHeader('Appearance'),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    _buildSettingTile(
                      icon: Icons.brightness_6,
                      title: 'Theme Mode',
                      subtitle: themeMode == ThemeMode.dark
                          ? 'Dark'
                          : themeMode == ThemeMode.light
                              ? 'Light'
                              : 'System',
                      trailing: SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode, size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode, size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.settings_suggest, size: 16),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (Set<ThemeMode> newSelection) {
                          ref.read(themeProvider.notifier).state = newSelection.first;
                        },
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Data & Storage Section
              _buildSectionHeader('Data & Storage'),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    _buildSettingTile(
                      icon: Icons.storage,
                      title: 'Max Historical Data Points',
                      subtitle: '${AppConstants.maxHistoricalDataPoints} records',
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        // Could open a dialog to change this
                      },
                    ),
                    const Divider(height: 1),
                    _buildSettingTile(
                      icon: Icons.delete_forever,
                      title: 'Clear All Data',
                      subtitle: 'Delete historical data and alerts',
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _clearAllData,
                      iconColor: AppTheme.errorRed,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Analytics Section
              _buildSectionHeader('Analytics'),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    _buildSettingTile(
                      icon: Icons.timeline,
                      title: 'Prediction Window',
                      subtitle: '${AppConstants.predictionWindowMinutes} minutes',
                      trailing: const Icon(Icons.chevron_right),
                    ),
                    const Divider(height: 1),
                    _buildSettingTile(
                      icon: Icons.warning_amber,
                      title: 'High Occupancy Threshold',
                      subtitle: '${(AppConstants.highOccupancyThreshold * 100).toInt()}%',
                      trailing: const Icon(Icons.chevron_right),
                    ),
                    const Divider(height: 1),
                    _buildSettingTile(
                      icon: Icons.error_outline,
                      title: 'Critical Threshold',
                      subtitle: '${(AppConstants.criticalOccupancyThreshold * 100).toInt()}%',
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Connection Section
              _buildSectionHeader('Connection'),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    _buildSettingTile(
                      icon: Icons.wifi,
                      title: 'ESP32 IP Address',
                      subtitle: AppConstants.esp32Ip,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        // Could open a dialog to change IP
                      },
                    ),
                    const Divider(height: 1),
                    _buildSettingTile(
                      icon: Icons.refresh,
                      title: 'Reconnect Delay',
                      subtitle: '${AppConstants.reconnectDelay.inSeconds} seconds',
                      trailing: const Icon(Icons.chevron_right),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text(
                        'Background Simulation Mode',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Simulate crowd activity and alerts when offline',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                      value: _simulationEnabled,
                      activeColor: AppTheme.primaryBlue,
                      onChanged: (value) async {
                        setState(() {
                          _simulationEnabled = value;
                        });
                        final wsService = ref.read(websocketServiceProvider);
                        await wsService.toggleSimulation(value);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // About Section
              _buildSectionHeader('About'),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    _buildSettingTile(
                      icon: Icons.info_outline,
                      title: 'App Version',
                      subtitle: _appVersion.isNotEmpty ? _appVersion : 'Loading...',
                    ),
                    const Divider(height: 1),
                    _buildSettingTile(
                      icon: Icons.code,
                      title: 'Build',
                      subtitle: 'Flutter ${AppConstants.version}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // App Info
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppTheme.primaryBlue, AppTheme.secondaryTeal],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.analytics,
                        size: 40,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppConstants.appName,
                      style: GoogleFonts.inter(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppConstants.tagline,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Made with ❤️ using Flutter',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    Color? iconColor,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (iconColor ?? AppTheme.primaryBlue).withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: iconColor ?? AppTheme.primaryBlue,
          size: 24,
        ),
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(
          fontSize: 13,
          color: Colors.grey[600],
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
