import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/occupancy_provider.dart';
import '../services/arduino_cloud_service.dart';
import '../services/analytics_service.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../core/theme.dart';
import '../widgets/stat_card.dart';
import '../widgets/status_banner.dart';
import '../widgets/trend_indicator.dart';
import '../widgets/led_matrix.dart';
import 'wifi_scan_screen.dart';
import 'bluetooth_scan_screen.dart';
import 'advanced_analytics_screen.dart';

class DashboardScreenNew extends ConsumerStatefulWidget {
  const DashboardScreenNew({super.key});

  @override
  ConsumerState<DashboardScreenNew> createState() => _DashboardScreenNewState();
}

class _DashboardScreenNewState extends ConsumerState<DashboardScreenNew> {
  final _analyticsService = AnalyticsService();
  final _dbService = DatabaseService.instance;
  final TextEditingController _capacityController = TextEditingController();
  
  int _capacity = 0;
  bool _capacityInitialised = false;
  Map<String, dynamic>? _prediction;

  @override
  void dispose() {
    _capacityController.dispose();
    super.dispose();
  }

  void _setCapacity(ArduinoCloudService service) {
    final value = int.tryParse(_capacityController.text);
    if (value == null || value <= 0) {
      _showSnackBar("Please enter a valid capacity", isError: true);
      return;
    }
    setState(() => _capacity = value);
    service.sendCommand({"type": "capacity", "value": value});
    _showSnackBar("Capacity updated successfully");
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.errorRed : AppTheme.successGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _loadPrediction(int currentCount, int maxCapacity) async {
    if (maxCapacity > 0) {
      final pred = await _analyticsService.predictOccupancy(
        currentCount: currentCount,
        maxCapacity: maxCapacity,
        minutesAhead: 30,
      );
      if (mounted) {
        setState(() => _prediction = pred);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(occupancyNotifierProvider);
    final service = ref.watch(websocketServiceProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Initialize capacity
    if (!_capacityInitialised && data.maxCapacity > 0) {
      _capacityInitialised = true;
      _capacity = data.maxCapacity;
      _capacityController.text = data.maxCapacity.toString();
      _loadPrediction(data.currentCount, data.maxCapacity);
      
      // Save to database
      _dbService.insertOccupancyData(data);
    } else if (_capacityInitialised && data.maxCapacity != _capacity &&
        !_capacityController.selection.isValid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _capacity = data.maxCapacity;
            _capacityController.text = data.maxCapacity.toString();
          });
        }
      });
    }

    final currentCount = data.currentCount;
    final remaining = _capacity - currentCount;
    final occupancyRate = _capacity > 0 ? (currentCount / _capacity) : 0.0;

    String statusText;
    String statusMessage;
    
    if (currentCount >= _capacity && _capacity > 0) {
      statusText = "CRITICAL";
      statusMessage = "Facility at maximum capacity - Restrict entry";
    } else if (_capacity > 0 && occupancyRate >= 0.8) {
      statusText = "WARNING";
      statusMessage = "High occupancy detected - Monitor closely";
    } else {
      statusText = "NORMAL";
      statusMessage = "Occupancy within safe limits";
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await _loadPrediction(data.currentCount, data.maxCapacity);
          },
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                _buildHeader(context),
                const SizedBox(height: 20),

                // Status Banner
                StatusBanner(
                  status: statusText,
                  message: statusMessage,
                  isConnected: service.isConnected,
                  deviceName: data.deviceName,
                ),
                const SizedBox(height: 20),

                // ── LCD Display with full-capacity timer ──────────────────
                _buildLcdDisplay(data.currentCount, data.maxCapacity, data.deviceName),
                const SizedBox(height: 20),

                // Main Stats
                _buildMainStats(currentCount, remaining, occupancyRate),
                const SizedBox(height: 16),

                // Secondary Stats
                _buildSecondaryStats(data),
                const SizedBox(height: 20),

                // Prediction Card
                if (_prediction != null) ...[
                  _buildPredictionCard(),
                  const SizedBox(height: 20),
                ],

                // Capacity Control
                _buildCapacityControl(service, isDark),
                const SizedBox(height: 20),

                // Quick Actions
                _buildQuickActions(context),
                const SizedBox(height: 20),

                // Gate Log
                if (data.gateLog.isNotEmpty) _buildGateLog(data.gateLog),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── LCD display with full-capacity countdown timer ───────────────────────
  Widget _buildLcdDisplay(int currentCount, int maxCapacity, String deviceName) {
    final isFull = maxCapacity > 0 && currentCount >= maxCapacity;
    final fullSince = NotificationService.instance.fullSince;

    final displayText = isFull
        ? 'FULL  $currentCount/$maxCapacity'
        : '$currentCount / $maxCapacity  ${maxCapacity > 0 ? ((currentCount / maxCapacity) * 100).toStringAsFixed(0) : 0}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.display_settings, color: AppTheme.primaryBlue, size: 18),
            const SizedBox(width: 8),
            Text(
              'LCD Display',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LedMatrix(
          displayText: displayText,
          isFull: isFull,
          fullSince: isFull ? fullSince : null,
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Real-time monitoring & analytics',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.analytics_outlined),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdvancedAnalyticsScreen()),
            );
          },
          tooltip: 'Advanced Analytics',
        ),
      ],
    );
  }

  Widget _buildMainStats(int currentCount, int remaining, double occupancyRate) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: StatCard(
            title: 'Current Occupancy',
            value: currentCount.toString(),
            icon: Icons.people,
            color: AppTheme.primaryBlue,
            subtitle: '${(occupancyRate * 100).toStringAsFixed(1)}% capacity',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatCard(
            title: 'Available',
            value: remaining.toString(),
            icon: Icons.event_available,
            color: AppTheme.successGreen,
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryStats(data) {
    return Row(
      children: [
        MiniStatCard(
          label: 'Flow Rate',
          value: data.flowRatePpm.toStringAsFixed(1),
          icon: Icons.speed,
          color: AppTheme.warningOrange,
        ),
        const SizedBox(width: 12),
        MiniStatCard(
          label: 'Gate Mode',
          value: data.gateMode,
          icon: Icons.sensor_door,
          color: AppTheme.accentPurple,
        ),
        const SizedBox(width: 12),
        MiniStatCard(
          label: 'ETA Full',
          value: data.estimatedMinutesToFull > 0 
              ? '${data.estimatedMinutesToFull}m' 
              : '—',
          icon: Icons.timer,
          color: AppTheme.secondaryTeal,
        ),
      ],
    );
  }

  Widget _buildPredictionCard() {
    final pred = _prediction!;
    final trend = pred['trend'] as String;
    final confidence = pred['confidence'] as double;
    final predictedCount = pred['predicted_count'] as int;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.psychology, color: AppTheme.accentPurple, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Predictive Analytics',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TrendIndicator(trend: trend, showValue: false),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildPredictionItem(
                    'Predicted (30min)',
                    predictedCount.toString(),
                    Icons.trending_up,
                  ),
                ),
                Expanded(
                  child: _buildPredictionItem(
                    'Confidence',
                    '${(confidence * 100).toStringAsFixed(0)}%',
                    Icons.verified,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: AppTheme.primaryBlue, size: 20),
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: Colors.grey[600],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildCapacityControl(ArduinoCloudService service, bool isDark) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.settings, color: AppTheme.primaryBlue),
                const SizedBox(width: 12),
                Text(
                  'Capacity Settings',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _capacityController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Maximum Capacity',
                hintText: 'Enter capacity',
                prefixIcon: const Icon(Icons.people_outline),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: isDark 
                    ? Colors.white.withOpacity(0.05) 
                    : Colors.grey[100],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _setCapacity(service),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Update Capacity'),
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

  Widget _buildQuickActions(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quick Actions',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    'Bluetooth',
                    Icons.bluetooth,
                    AppTheme.primaryBlue,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BluetoothScanScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    'WiFi',
                    Icons.wifi,
                    AppTheme.secondaryTeal,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const WifiScanScreen()),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGateLog(List<String> logs) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history, color: AppTheme.primaryBlue),
                const SizedBox(width: 12),
                Text(
                  'Recent Activity',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...logs.take(5).map((entry) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}
