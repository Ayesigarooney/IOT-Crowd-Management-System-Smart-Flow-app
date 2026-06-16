import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/occupancy_provider.dart';
import '../services/arduino_cloud_service.dart';
import 'wifi_scan_screen.dart';
import 'bluetooth_scan_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  // Starts at 0 — will be overwritten the moment the first ESP32 packet arrives.
  // The TextEditingController is kept in sync whenever new data comes in.
  int _capacity = 0;
  final TextEditingController _capacityController =
      TextEditingController(text: "");

  bool _capacityInitialised = false;

  void _setCapacity(ArduinoCloudService service) {
    final value = int.tryParse(_capacityController.text);
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Enter valid capacity")));
      return;
    }
    setState(() => _capacity = value);
    // Send capacity update to ESP32 over WebSocket
    service.sendCommand({"type": "capacity", "value": value});
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text("Capacity updated")));
  }

  @override
  Widget build(BuildContext context) {
    // Use the unified notifier so BLE / WiFi / WebSocket data all feed here
    final data    = ref.watch(occupancyNotifierProvider);
    final service = ref.watch(websocketServiceProvider);

    // Seed the local capacity field from the ESP32's authoritative value
    // the first time real data arrives (or whenever it changes remotely).
    if (!_capacityInitialised && data.maxCapacity > 0) {
      _capacityInitialised = true;
      _capacity = data.maxCapacity;
      _capacityController.text = data.maxCapacity.toString();
    } else if (_capacityInitialised && data.maxCapacity != _capacity &&
        !_capacityController.selection.isValid) {
      // Keep in sync if the ESP32 capacity changes (e.g. reset from another client)
      // but don't overwrite while the user is actively typing.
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
    final remaining    = _capacity - currentCount;

    String statusText;
    Color  statusColor;

    if (currentCount >= _capacity && _capacity > 0) {
      statusText  = "FULL - RESTRICT ENTRY";
      statusColor = Colors.red;
    } else if (_capacity > 0 && currentCount >= (_capacity * 0.8)) {
      statusText  = "HIGH OCCUPANCY";
      statusColor = Colors.orange;
    } else {
      statusText  = "SAFE";
      statusColor = Colors.green;
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ═══════════════ SYSTEM STATUS ═══════════════
            _card(
              borderColor: service.isConnected ? Colors.green : Colors.red,
              child: Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: service.isConnected ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    service.isConnected ? "SYSTEM ONLINE" : "SYSTEM OFFLINE",
                    style: const TextStyle(
                      color:      Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  // Show device name from ESP32
                  Text(
                    data.deviceName,
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ═══════════════ STATUS CARD ═══════════════
            _card(
              borderColor: statusColor,
              child: Column(
                children: [
                  Text("STATUS",
                      style: TextStyle(
                          color:         Colors.grey[400],
                          letterSpacing: 2,
                          fontSize:      12)),
                  const SizedBox(height: 10),
                  Text(statusText,
                      style: TextStyle(
                          color:      statusColor,
                          fontSize:   18,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text("$currentCount / $_capacity",
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14)),
                  if (data.recommendation.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      data.recommendation,
                      style: TextStyle(
                          color:    Colors.grey[400],
                          fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ═══════════════ MINI CARDS ROW ═══════════════
            Row(
              children: [
                _miniCard("CURRENT",   currentCount.toString(),
                    Icons.people,          Colors.blue),
                const SizedBox(width: 12),
                _miniCard("REMAINING", remaining.toString(),
                    Icons.event_available, Colors.green),
                const SizedBox(width: 12),
                _miniCard("PPM",
                    data.flowRatePpm.toStringAsFixed(1),
                    Icons.speed,           Colors.orange),
              ],
            ),

            const SizedBox(height: 14),

            // ═══════════════ EXTRA INFO ROW ═══════════════
            Row(
              children: [
                _miniCard("GATE",
                    data.gateMode,
                    Icons.sensor_door,     Colors.purple),
                const SizedBox(width: 12),
                _miniCard("ETA FULL",
                    data.estimatedMinutesToFull > 0
                        ? "${data.estimatedMinutesToFull}m"
                        : "—",
                    Icons.timer,           Colors.teal),
              ],
            ),

            const SizedBox(height: 14),

            // ═══════════════ MAX CAPACITY INPUT ═══════════════
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("MAX CAPACITY",
                      style: TextStyle(
                          color:      Colors.white,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    controller:   _capacityController,
                    keyboardType: TextInputType.number,
                    style:        const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText:  "Enter capacity",
                      hintStyle: TextStyle(color: Colors.grey[500]),
                      filled:    true,
                      fillColor: const Color(0xFF1F2937),
                      border:    OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:   BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _setCapacity(service),
                      icon:  const Icon(Icons.send),
                      label: const Text("UPDATE CAPACITY"),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ═══════════════ CONNECT DEVICE ═══════════════
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("CONNECT DEVICE",
                      style: TextStyle(
                          color:      Colors.white,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const BluetoothScanScreen())),
                          icon:  const Icon(Icons.bluetooth),
                          label: const Text("Bluetooth"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const WifiScanScreen())),
                          icon:  const Icon(Icons.wifi),
                          label: const Text("WiFi"),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ═══════════════ GATE LOG ═══════════════
            if (data.gateLog.isNotEmpty) ...[
              const SizedBox(height: 14),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("GATE LOG",
                        style: TextStyle(
                            color:      Colors.white,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...data.gateLog.map((entry) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            entry,
                            style: TextStyle(
                                color:    Colors.grey[400],
                                fontSize: 12),
                          ),
                        )),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── WIDGET HELPERS ────────────────────────────────────────────
  Widget _card({required Widget child, Color? borderColor}) {
    return Container(
      width:   double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:        const Color(0xFF111827),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: borderColor ?? Colors.transparent, width: 1.2),
      ),
      child: child,
    );
  }

  Widget _miniCard(
      String title, String value, IconData icon, Color color) {
    return Expanded(
      child: _card(
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   16,
                    fontWeight: FontWeight.bold)),
            Text(title,
                style:
                    const TextStyle(color: Colors.grey, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
