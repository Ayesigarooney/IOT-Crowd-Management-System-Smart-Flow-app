import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/occupancy_provider.dart';
import '../services/arduino_cloud_service.dart';

class LiveMonitorScreen extends ConsumerStatefulWidget {
  const LiveMonitorScreen({super.key});

  @override
  ConsumerState<LiveMonitorScreen> createState() => _LiveMonitorScreenState();
}

class _LiveMonitorScreenState extends ConsumerState<LiveMonitorScreen> {
  final List<FlSpot> minuteData = [];
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();

    final service = ref.read(websocketServiceProvider);

    _sub = service.dataStream.listen((data) {
      setState(() {
        minuteData.add(
          FlSpot(
            minuteData.length.toDouble(),
            data.flowRatePpm,
          ),
        );

        if (minuteData.length > 60) {
          minuteData.removeAt(0);
        }
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service      = ref.watch(websocketServiceProvider);
    // Use the unified notifier — works whether data came via BLE, WiFi, or WS
    final data         = ref.watch(occupancyNotifierProvider);
    final isOnline     = service.isConnected;

    // Use the real maxCapacity from the ESP32, not a hardcoded constant
    final capacityLimit = data.maxCapacity.toDouble();
    final latestFlow    = data.flowRatePpm;
    final isOverCapacity = latestFlow >= capacityLimit && capacityLimit > 0;

    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),

      // ═══════════════ APP BAR ═══════════════
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        elevation: 0,
        title: const Text(
          "Live Monitor",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          Row(
            children: [
              Icon(
                Icons.circle,
                size:  10,
                color: isOnline ? Colors.green : Colors.red,
              ),
              const SizedBox(width: 6),
              Text(
                isOnline ? "Live" : "Offline",
                style: TextStyle(
                  color:    isOnline ? Colors.green : Colors.red,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
        ],
      ),

      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ═══════════════ ALERT CARD ═══════════════
            if (isOverCapacity)
              Container(
                padding: const EdgeInsets.all(12),
                margin:  const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color:        Colors.red.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border:       Border.all(color: Colors.red),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning, color: Colors.red),
                    SizedBox(width: 10),
                    Text(
                      "CAPACITY EXCEEDED",
                      style: TextStyle(
                        color:      Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  ],
                ),
              ),

            // ═══════════════ CURRENT OCCUPANCY SUMMARY ═══════════════
            Card(
              color: const Color(0xFF111827),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Current Occupancy",
                            style: TextStyle(color: Colors.white)),
                        const SizedBox(height: 4),
                        Text(
                          "${data.currentCount} / ${data.maxCapacity}",
                          style: const TextStyle(
                              color:      Colors.white,
                              fontSize:   18,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "${latestFlow.toStringAsFixed(1)} ppm",
                          style: TextStyle(
                            color:      isOverCapacity
                                ? Colors.red
                                : Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize:   16,
                          ),
                        ),
                        const Text(
                          "PPM = People Per Minute",
                          style: TextStyle(
                              color:    Colors.grey,
                              fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ═══════════════ CHART ═══════════════
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color:        const Color(0xFF111827),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(14),
                child: minuteData.isEmpty
                    ? const Center(
                        child: Text(
                          "Waiting for data...",
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : LineChart(
                        LineChartData(
                          gridData: FlGridData(
                            show:               true,
                            drawVerticalLine:   false,
                            horizontalInterval: 10,
                            getDrawingHorizontalLine: (value) => FlLine(
                              color:       Colors.white.withOpacity(0.05),
                              strokeWidth: 1,
                            ),
                          ),

                          titlesData: const FlTitlesData(
                            topTitles:    AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            rightTitles:  AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            bottomTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                          ),

                          borderData: FlBorderData(show: false),

                          minX: 0,
                          maxX: minuteData.isEmpty
                              ? 10
                              : minuteData.length.toDouble(),

                          minY: 0,
                          maxY: _maxY(capacityLimit),

                          lineBarsData: [
                            LineChartBarData(
                              spots:    minuteData,
                              isCurved: true,
                              barWidth: 3,
                              color:    Colors.green,
                              dotData:  const FlDotData(show: false),
                              belowBarData: BarAreaData(
                                show:  true,
                                color: Colors.green.withOpacity(0.12),
                              ),
                            ),
                          ],

                          // Red dashed line at the real max capacity
                          extraLinesData: ExtraLinesData(
                            horizontalLines: [
                              HorizontalLine(
                                y:           capacityLimit,
                                color:       Colors.red,
                                strokeWidth: 2,
                                dashArray:   [6, 4],
                                label: HorizontalLineLabel(
                                  show:          true,
                                  labelResolver: (_) =>
                                      "MAX ${data.maxCapacity}",
                                  style: const TextStyle(
                                      color:    Colors.red,
                                      fontSize: 11),
                                ),
                              )
                            ],
                          ),
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 12),

            // ═══════════════ STATUS FOOTER ═══════════════
            Card(
              color: const Color(0xFF111827),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Live ESP32 Stream",
                        style: TextStyle(color: Colors.grey)),
                    Text(
                      isOnline ? "Updates active" : "Disconnected",
                      style: TextStyle(
                        color: isOnline
                            ? Colors.green.shade300
                            : Colors.red,
                      ),
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _maxY(double capacityLimit) {
    double maxVal = capacityLimit;
    if (minuteData.isNotEmpty) {
      final dataMax =
          minuteData.map((e) => e.y).reduce((a, b) => a > b ? a : b);
      if (dataMax > maxVal) maxVal = dataMax;
    }
    return (maxVal * 1.3).ceilToDouble();
  }
}
