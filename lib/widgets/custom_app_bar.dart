import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/occupancy_provider.dart';
import '../services/arduino_cloud_service.dart';
import '../screens/settings_screen.dart';     // ← Fixed import

class CustomAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const CustomAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occupancyAsync = ref.watch(occupancyProvider);
    final service = ref.watch(websocketServiceProvider);

    return AppBar(
      elevation: 6,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
      title: const Row(
        children: [
          Icon(Icons.people, color: Colors.white, size: 28),
          SizedBox(width: 12),
          Text(
            'CrowdFlow',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 22,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
      actions: [
        // Live Count Badge
        occupancyAsync.when(
          data: (data) => service.isConnected
              ? Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Chip(
                    backgroundColor: Colors.green.withOpacity(0.25),
                    side: const BorderSide(color: Colors.green, width: 1.5),
                    label: Text(
                      '${data.currentCount}',
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    avatar: const Icon(Icons.person, color: Colors.green, size: 20),
                  ),
                )
              : const SizedBox.shrink(),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),

        // Online / Offline Status
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Row(
            children: [
              Icon(
                Icons.circle,
                color: service.isConnected ? Colors.green : Colors.red,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                service.isConnected ? "Online" : "Offline",
                style: TextStyle(
                  color: service.isConnected ? Colors.green : Colors.red,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),

        // Settings Button
        IconButton(
          icon: const Icon(Icons.settings, color: Colors.white, size: 26),
          tooltip: 'Settings',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ),
        ),
      ],
    );
  }
}