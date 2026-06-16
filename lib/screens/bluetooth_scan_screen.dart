import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' hide BluetoothService;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/theme.dart';
import '../providers/occupancy_provider.dart';
import '../services/bluetooth_service.dart';

class BluetoothScanScreen extends ConsumerStatefulWidget {
  const BluetoothScanScreen({super.key});

  @override
  ConsumerState<BluetoothScanScreen> createState() =>
      _BluetoothScanScreenState();
}

class _BluetoothScanScreenState extends ConsumerState<BluetoothScanScreen> {
  // ── Scan state ─────────────────────────────────────────────────────────────
  final Map<String, ScanResult> _found = {};
  bool _isScanning = false;
  BluetoothAdapterState _btState = BluetoothAdapterState.unknown;

  // ── Connection state ───────────────────────────────────────────────────────
  String? _connectedId;
  String  _statusMsg = '';
  bool    _statusErr = false;

  // ── Subscriptions ──────────────────────────────────────────────────────────
  StreamSubscription? _scanSub;
  StreamSubscription? _isScanSub;
  StreamSubscription? _btStateSub;
  StreamSubscription? _connSub;
  StreamSubscription? _statusSub;

  BleService get _ble => ref.read(bluetoothServiceProvider);

  bool get _btOn => _btState == BluetoothAdapterState.on;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _isScanSub?.cancel();
    _btStateSub?.cancel();
    _connSub?.cancel();
    _statusSub?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  Future<void> _init() async {
    // ── 1. Request permissions first ─────────────────────────────────────────
    final granted = await BleService.requestPermissions();
    if (!granted) {
      _setStatus('Bluetooth permissions denied — tap to open settings',
          error: true);
      return;
    }

    // ── 2. Listen to adapter state changes (on/off/unavailable) ─────────────
    // This fires immediately with the current state, then on every change.
    _btStateSub = FlutterBluePlus.adapterState.listen((state) {
      if (!mounted) return;
      final wasOn = _btOn;
      setState(() => _btState = state);

      if (state == BluetoothAdapterState.on) {
        // BT just turned on — start scanning automatically
        if (!wasOn) {
          _setStatus('Bluetooth turned on — scanning…');
          _startScan();
        }
      } else if (state == BluetoothAdapterState.off) {
        // BT turned off — stop scan, clear results, show friendly message
        FlutterBluePlus.stopScan();
        setState(() { _found.clear(); _isScanning = false; });
        _setStatus(''); // clear status — the full-screen card handles messaging
      }
    });

    // ── 3. Track scanning state ───────────────────────────────────────────────
    _isScanSub = FlutterBluePlus.isScanning.listen((v) {
      if (mounted) setState(() => _isScanning = v);
    });

    // ── 4. Accumulate scan results ────────────────────────────────────────────
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        _found[r.device.remoteId.str] = r;
      }
      if (mounted) setState(() {});
    });

    // ── 5. Mirror BLE service streams ─────────────────────────────────────────
    _connSub = _ble.connectionStream.listen((connected) {
      if (mounted) setState(() { if (!connected) _connectedId = null; });
    });

    _statusSub = _ble.statusStream.listen((msg) {
      _setStatus(msg,
          error: msg.toLowerCase().contains('fail') ||
              msg.toLowerCase().contains('error') ||
              msg.toLowerCase().contains('denied') ||
              msg.toLowerCase().contains('not found'));
    });

    // ── 6. Start scan if BT is already on ────────────────────────────────────
    if (_btOn) _startScan();
  }

  // ── Scan ───────────────────────────────────────────────────────────────────

  Future<void> _startScan() async {
    // Guard: never attempt scan when BT is off
    if (!_btOn) {
      _setStatus(''); // let the full-screen card handle the message
      return;
    }

    _found.clear();
    if (mounted) setState(() {});
    _setStatus('Scanning for SmartFlow devices…');

    try {
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 12),
      );
    } on Exception catch (e) {
      final msg = e.toString().toLowerCase();

      // Friendly messages for known error conditions
      if (msg.contains('bluetooth must be') ||
          msg.contains('bluetooth is off') ||
          msg.contains('turn on')) {
        // Don't show the raw PlatformException — the full-screen card handles it
        setState(() => _btState = BluetoothAdapterState.off);
        _setStatus('');
      } else if (msg.contains('permission') || msg.contains('denied')) {
        _setStatus('Bluetooth permission denied — tap to open settings',
            error: true);
      } else {
        _setStatus('Scan failed — please try again', error: true);
      }
    }
  }

  // ── Connect ────────────────────────────────────────────────────────────────

  Future<void> _connect(BluetoothDevice device) async {
    if (_connectedId != null) {
      // Disconnect current device first
      await _ble.disconnect();
      setState(() => _connectedId = null);
    }

    setState(() => _connectedId = device.remoteId.str); // optimistic

    final ok = await _ble.connectTo(device);

    if (mounted) {
      setState(() {
        if (!ok) _connectedId = null;
      });
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Connected to ${_deviceName(device)}'),
          backgroundColor: AppTheme.successGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    }
  }

  Future<void> _disconnect() async {
    await _ble.disconnect();
    if (mounted) setState(() => _connectedId = null);
    _setStatus('Disconnected');
  }

  // ── Send command (same API as WiFi/WebSocket) ──────────────────────────────

  Future<void> _sendCommand(Map<String, dynamic> cmd) async {
    final ok = await _ble.sendCommand(cmd);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Command failed — not connected'),
        backgroundColor: AppTheme.errorRed,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _setStatus(String msg, {bool error = false}) {
    if (mounted) setState(() { _statusMsg = msg; _statusErr = error; });
  }

  String _deviceName(BluetoothDevice d) {
    final n = d.platformName;
    return n.isNotEmpty ? n : d.remoteId.str;
  }

  bool _isSmartFlow(ScanResult r) {
    final name = (r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName)
        .toLowerCase();
    return name.contains('smartflow') ||
        name.contains('crowdflow') ||
        name.contains('esp32');
  }

  List<ScanResult> get _sortedResults {
    final list = _found.values.toList();
    list.sort((a, b) {
      final aEsp = _isSmartFlow(a);
      final bEsp = _isSmartFlow(b);
      if (aEsp != bEsp) return aEsp ? -1 : 1;
      return b.rssi.compareTo(a.rssi);
    });
    return list;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isConnected = _connectedId != null && _ble.isConnected;

    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        title: Text('Bluetooth Devices',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: (_isScanning || !_btOn) ? null : _startScan,
            tooltip: 'Rescan',
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Bluetooth state: unknown (initialising) ────────────────────
          if (_btState == BluetoothAdapterState.unknown) ...[
            const Expanded(
              child: Center(child: CircularProgressIndicator()),
            ),
          ]
          // ── Bluetooth OFF / unavailable full-screen card ───────────────
          else if (!_btOn) ...[
            Expanded(child: _BluetoothOffCard(
              state: _btState,
              onRetry: _init,
            )),
          ] else ...[
            // ── Status banner ────────────────────────────────────────────
            if (_statusMsg.isNotEmpty)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: _statusErr
                    ? AppTheme.errorRed.withOpacity(0.15)
                    : AppTheme.successGreen.withOpacity(0.10),
                child: Row(
                  children: [
                    Icon(
                      _statusErr ? Icons.error_outline : Icons.info_outline,
                      size: 16,
                      color: _statusErr
                          ? AppTheme.errorRed
                          : AppTheme.successGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_statusMsg,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: _statusErr
                                ? AppTheme.errorRed
                                : AppTheme.successGreen,
                          )),
                    ),
                  ],
                ),
              ),

            if (_isScanning) const LinearProgressIndicator(minHeight: 2),

            // ── Connected device panel ───────────────────────────────────
            if (isConnected && _ble.connectedDevice != null)
              _ConnectedPanel(
                device: _ble.connectedDevice!,
                onDisconnect: _disconnect,
                onSendCommand: _sendCommand,
              ),

            // ── Scan button ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isScanning ? null : _startScan,
                  icon: _isScanning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.bluetooth_searching),
                  label: Text(
                    _isScanning ? 'Scanning…' : 'Scan for Devices',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),

            // ── Device list ──────────────────────────────────────────────
            Expanded(
              child: _sortedResults.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.bluetooth_disabled,
                              size: 56, color: Colors.grey[600]),
                          const SizedBox(height: 12),
                          Text(
                            _isScanning
                                ? 'Scanning for devices…'
                                : 'No devices found.\nMake sure the ESP32 is powered on.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                                color: Colors.grey[500], fontSize: 14),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _sortedResults.length,
                      itemBuilder: (_, i) =>
                          _buildDeviceTile(_sortedResults[i]),
                    ),
            ),
          ],
        ],
      ),
    );
  }
  Widget _buildDeviceTile(ScanResult r) {
    final device     = r.device;
    final name       = r.advertisementData.advName.isNotEmpty
        ? r.advertisementData.advName
        : device.platformName.isNotEmpty
            ? device.platformName
            : 'Unknown Device';
    final mac        = device.remoteId.str;
    final isConn     = _connectedId == mac && _ble.isConnected;
    final isEsp      = _isSmartFlow(r);
    final rssi       = r.rssi;
    final signalIcon = rssi >= -60
        ? Icons.signal_cellular_4_bar
        : rssi >= -75
            ? Icons.signal_cellular_alt_2_bar
            : Icons.signal_cellular_alt_1_bar;

    return Card(
      color: isEsp
          ? AppTheme.primaryBlue.withOpacity(0.12)
          : const Color(0xFF111827),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isEsp
            ? BorderSide(color: AppTheme.primaryBlue.withOpacity(0.4))
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              isConn ? Icons.bluetooth_connected : Icons.bluetooth,
              color: isConn
                  ? AppTheme.successGreen
                  : isEsp
                      ? AppTheme.primaryBlue
                      : Colors.grey,
              size: 28,
            ),
            if (isEsp)
              Positioned(
                right: -4, bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                      color: AppTheme.primaryBlue, shape: BoxShape.circle),
                  child: const Icon(Icons.memory, size: 10, color: Colors.white),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(name,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight:
                        isEsp ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  )),
            ),
            if (isEsp)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('ESP32',
                    style: GoogleFonts.inter(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w700)),
              ),
          ],
        ),
        subtitle: Text(
          isConn ? '✓ Connected' : '$rssi dBm  •  $mac',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: isConn ? AppTheme.successGreen : Colors.grey[500],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(signalIcon, size: 18, color: Colors.grey[500]),
            const SizedBox(width: 8),
            Icon(
              isConn ? Icons.check_circle : Icons.arrow_forward_ios,
              color: isConn ? AppTheme.successGreen : Colors.white38,
              size: isConn ? 22 : 16,
            ),
          ],
        ),
        onTap: () => isConn ? _disconnect() : _connect(device),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Connected device panel — shows live data + quick commands
// ─────────────────────────────────────────────────────────────────────────────
class _ConnectedPanel extends ConsumerWidget {
  const _ConnectedPanel({
    required this.device,
    required this.onDisconnect,
    required this.onSendCommand,
  });

  final BluetoothDevice device;
  final VoidCallback onDisconnect;
  final Future<void> Function(Map<String, dynamic>) onSendCommand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occupancy = ref.watch(occupancyNotifierProvider);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.successGreen.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.successGreen.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Row(
            children: [
              const Icon(Icons.bluetooth_connected,
                  color: Colors.greenAccent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  device.platformName.isNotEmpty
                      ? device.platformName
                      : device.remoteId.str,
                  style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14),
                ),
              ),
              TextButton.icon(
                onPressed: onDisconnect,
                icon: const Icon(Icons.link_off, size: 16),
                label: Text('Disconnect',
                    style: GoogleFonts.inter(fontSize: 12)),
                style: TextButton.styleFrom(
                    foregroundColor: AppTheme.errorRed),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Live stats ───────────────────────────────────────────────────
          Row(
            children: [
              _statChip('Count',
                  '${occupancy.currentCount}/${occupancy.maxCapacity}',
                  AppTheme.primaryBlue),
              const SizedBox(width: 8),
              _statChip('Status', occupancy.status,
                  occupancy.status == 'SAFE'
                      ? AppTheme.successGreen
                      : occupancy.status == 'WARNING'
                          ? AppTheme.warningOrange
                          : AppTheme.errorRed),
              const SizedBox(width: 8),
              _statChip('Flow',
                  '${occupancy.flowRatePpm.toStringAsFixed(1)} PPM',
                  AppTheme.secondaryTeal),
            ],
          ),
          const SizedBox(height: 12),

          // ── Quick commands ───────────────────────────────────────────────
          Text('Quick Commands',
              style: GoogleFonts.inter(
                  fontSize: 11,
                  color: Colors.white38,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _cmdButton('Open Entry', Icons.door_front_door_outlined,
                  AppTheme.successGreen, () {
                onSendCommand(
                    {'cmd': 'open_gate', 'gate': 'entry', 'duration_ms': 3000});
              }),
              _cmdButton('Open Exit', Icons.exit_to_app_outlined,
                  AppTheme.secondaryTeal, () {
                onSendCommand(
                    {'cmd': 'open_gate', 'gate': 'exit', 'duration_ms': 3000});
              }),
              _cmdButton('Close All', Icons.lock_outline, AppTheme.warningOrange,
                  () {
                onSendCommand({'cmd': 'close_gate', 'gate': 'entry', 'duration_ms': 10000});
                onSendCommand({'cmd': 'close_gate', 'gate': 'exit',  'duration_ms': 10000});
              }),
              _cmdButton('Reset Count', Icons.restart_alt, AppTheme.accentPurple,
                  () {
                onSendCommand({'cmd': 'reset_counter'});
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(value,
                style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
            Text(label,
                style: GoogleFonts.inter(fontSize: 10, color: Colors.white38)),
          ],
        ),
      ),
    );
  }

  Widget _cmdButton(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(label,
                style: GoogleFonts.inter(
                    fontSize: 12,
                    color: color,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bluetooth OFF / unavailable full-screen card
// ─────────────────────────────────────────────────────────────────────────────
class _BluetoothOffCard extends StatelessWidget {
  const _BluetoothOffCard({required this.state, required this.onRetry});

  final BluetoothAdapterState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isUnavailable = state == BluetoothAdapterState.unavailable;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Animated icon ──────────────────────────────────────────────
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.blueAccent.withOpacity(0.1),
                shape: BoxShape.circle,
                border: Border.all(
                    color: Colors.blueAccent.withOpacity(0.3), width: 2),
              ),
              child: Icon(
                isUnavailable
                    ? Icons.bluetooth_disabled
                    : Icons.bluetooth_outlined,
                size: 52,
                color: Colors.blueAccent.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 24),

            // ── Title ──────────────────────────────────────────────────────
            Text(
              isUnavailable
                  ? 'Bluetooth Not Available'
                  : 'Please Turn On Bluetooth',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),

            // ── Subtitle ───────────────────────────────────────────────────
            Text(
              isUnavailable
                  ? 'This device does not support Bluetooth or it is not accessible.'
                  : 'Bluetooth is currently off.\nTurn it on to scan for and connect to your SmartFlow ESP32 device.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.white54,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 32),

            if (!isUnavailable) ...[
              // ── Open BT settings button ────────────────────────────────
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    // On Android this opens the Bluetooth settings panel
                    await FlutterBluePlus.turnOn();
                  },
                  icon: const Icon(Icons.bluetooth, size: 20),
                  label: Text(
                    'Turn On Bluetooth',
                    style: GoogleFonts.inter(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Open app settings (for permission issues) ──────────────
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => openAppSettings(),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: Text(
                    'Open App Settings',
                    style: GoogleFonts.inter(fontSize: 14),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white54,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Retry ──────────────────────────────────────────────────
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text('Retry',
                    style: GoogleFonts.inter(fontSize: 13)),
                style: TextButton.styleFrom(foregroundColor: Colors.white38),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
