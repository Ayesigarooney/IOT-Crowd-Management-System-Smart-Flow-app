import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/occupancy_provider.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import 'dashboard_screen_new.dart';
import 'live_monitor_screen.dart';
import 'analytics_screen.dart';
import 'controls_screen.dart';
import 'alerts_screen_new.dart';
import 'settings_screen.dart';
import 'ai_assistant_screen.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    DashboardScreenNew(),
    LiveMonitorScreen(),
    AnalyticsScreen(),
    ControlsScreen(),
    AlertsScreenNew(),
    AiAssistantScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(websocketServiceProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // ================= APP BAR =================
      appBar: AppBar(
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primaryBlue, AppTheme.secondaryTeal],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.analytics, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Text(
              AppConstants.appName,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          // Count Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryBlue.withOpacity(0.2),
                  AppTheme.secondaryTeal.withOpacity(0.2),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppTheme.primaryBlue.withOpacity(0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.people,
                  size: 16,
                  color: AppTheme.primaryBlue,
                ),
                const SizedBox(width: 6),
                Text(
                  "${ref.watch(occupancyProvider).value?.currentCount ?? 0}",
                  style: GoogleFonts.inter(
                    color: AppTheme.primaryBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),

          // Connection Status
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: service.isConnected
                    ? AppTheme.successGreen.withOpacity(0.1)
                    : AppTheme.errorRed.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: service.isConnected
                      ? AppTheme.successGreen.withOpacity(0.3)
                      : AppTheme.errorRed.withOpacity(0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: service.isConnected
                          ? AppTheme.successGreen
                          : AppTheme.errorRed,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    service.isConnected ? "Online" : "Offline",
                    style: GoogleFonts.inter(
                      color: service.isConnected
                          ? AppTheme.successGreen
                          : AppTheme.errorRed,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),

      // ================= BODY =================
      body: _screens[_currentIndex],

      // ================= BOTTOM NAV =================
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? AppTheme.darkCard : AppTheme.lightCard,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.dashboard_outlined, Icons.dashboard, 'Home'),
                _buildNavItem(1, Icons.monitor_heart_outlined, Icons.monitor_heart, 'Live'),
                _buildNavItem(2, Icons.bar_chart_outlined, Icons.bar_chart, 'Stats'),
                _buildNavItem(3, Icons.tune_outlined, Icons.tune, 'Control'),
                _buildNavItem(4, Icons.notifications_outlined, Icons.notifications, 'Alerts'),
                _buildNavItem(5, Icons.smart_toy_outlined, Icons.smart_toy_rounded, 'AI'),
                _buildNavItem(6, Icons.settings_outlined, Icons.settings, 'Settings'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, IconData activeIcon, String label) {
    final isSelected = _currentIndex == index;
    final isAI = label == 'AI';

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentIndex = index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isAI
                    ? AppTheme.accentPurple.withOpacity(0.12)
                    : AppTheme.primaryBlue.withOpacity(0.1))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              isAI
                  ? ShaderMask(
                      shaderCallback: (bounds) => LinearGradient(
                        colors: isSelected
                            ? [AppTheme.primaryBlue, AppTheme.accentPurple]
                            : [Colors.grey, Colors.grey],
                      ).createShader(bounds),
                      child: Icon(
                        isSelected ? activeIcon : icon,
                        color: Colors.white,
                        size: 24,
                      ),
                    )
                  : Icon(
                      isSelected ? activeIcon : icon,
                      color: isSelected ? AppTheme.primaryBlue : Colors.grey,
                      size: 24,
                    ),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? (isAI ? AppTheme.accentPurple : AppTheme.primaryBlue)
                      : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}