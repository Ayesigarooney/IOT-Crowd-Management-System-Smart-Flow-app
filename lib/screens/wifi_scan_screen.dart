import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:wifi_iot/wifi_iot.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:network_info_plus/network_info_plus.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../models/occupancy_data.dart';
import '../providers/occupancy_provider.dart';
import '../services/connection_service.dart';

class WifiScanScreen extends ConsumerStatefulWidget {
  const WifiScanScreen({super.key});

  @override
  ConsumerState<WifiScanScreen> createState() => _WifiScanScreenState();
}

class _WifiScanScreenState extends ConsumerState<WifiScanScreen> {
  List<WifiNetwork> _wifiList   = [];
  bool _isScanning              = false;
  bool _wifiEnabled             = true;
  bool _isConnecting            = false;
  String? _connectedSsid;
  String? _statusMessage;
  bool _statusIsError           = false;

  final _networkInfo        = NetworkInfo();
  final _connectionService  = ConnectionService();

  // â”€â”€ Lifecycle â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  @override
  void initState() {
    super.initState();
    _scanWifi();
  }

  // â”€â”€ WiFi scan â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _scanWifi() async {
    setState(() { _isScanning = true; _wifiList = []; });

    try {
      await [
        Permission.locationWhenInUse,
        Permission.nearbyWifiDevices,
      ].request();

      _wifiEnabled = await WiFiForIoTPlugin.isEnabled() ?? false;
      if (!_wifiEnabled) {
        _setStatus('WiFi is OFF â€” please enable WiFi first', error: true);
        setState(() => _isScanning = false);
        return;
      }

      await WiFiForIoTPlugin.forceWifiUsage(true);
      await Future.delayed(const Duration(seconds: 1));

      final raw = await WiFiForIoTPlugin.loadWifiList() ?? [];
      final unique = <String, WifiNetwork>{};
      for (final n in raw) {
        final ssid = n.ssid;
        if (ssid != null && ssid.isNotEmpty && ssid != '<unknown ssid>') {
          unique[ssid] = n;
        }
      }

      // Sort: SmartFlow networks first, then by signal strength
      final sorted = unique.values.toList()
        ..sort((a, b) {
          final aIsEsp = _isSmartFlowNetwork(a.ssid ?? '');
          final bIsEsp = _isSmartFlowNetwork(b.ssid ?? '');
          if (aIsEsp != bIsEsp) return aIsEsp ? -1 : 1;
          return (b.level ?? -100).compareTo(a.level ?? -100);
        });

      setState(() { _wifiList = sorted; _isScanning = false; });
    } catch (e) {
      _setStatus('Scan failed: $e', error: true);
      setState(() => _isScanning = false);
    }
  }

  bool _isSmartFlowNetwork(String ssid) {
    final s = ssid.toLowerCase();
    return s.contains('smartflow') ||
        s.contains('crowdflow') ||
        s.contains('esp32') ||
        s.contains('arduino') ||
        s.contains('iot');
  }

  // â”€â”€ Connect & discover IP â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _connectAndSetup(String ssid, String password) async {
    setState(() { _isConnecting = true; });
    _setStatus('Connecting to $ssidâ€¦');

    try {
      // â”€â”€ Step 1: Connect to the ESP32 hotspot â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      final connected = await WiFiForIoTPlugin.connect(
        ssid,
        password: password,
        security: password.isEmpty ? NetworkSecurity.NONE : NetworkSecurity.WPA,
        joinOnce: true,
        withInternet: false,
      );

      if (!connected) {
        _setStatus('Failed to connect to $ssid â€” check the password', error: true);
        setState(() => _isConnecting = false);
        return;
      }

      setState(() => _connectedSsid = ssid);
      _setStatus('Connected to $ssid â€” discovering ESP32â€¦');

      // â”€â”€ Step 2: Wait for DHCP (up to 6 seconds) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      final ip = await _discoverEsp32Ip();

      if (ip == null) {
        _setStatus(
          'Could not find ESP32 on the network.\n'
          'Make sure you are connected to the SmartFlow-ESP32 hotspot.',
          error: true,
        );
        setState(() => _isConnecting = false);
        return;
      }

      _setStatus('ESP32 found at $ip â€” connecting WebSocketâ€¦');

      // â”€â”€ Step 3: Save IP and reconnect WebSocket â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      await _connectionService.saveIp(ip);
      AppConstants.esp32Ip = ip;

      // Tell the existing WebSocket service to reconnect with the new IP
      final wsService = ref.read(websocketServiceProvider);
      await wsService.updateIpAndReconnect(ip);

      // â”€â”€ Step 4: Quick HTTP fetch to confirm data â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      await _fetchHttpData(ip);

      _setStatus('âœ… Connected to ESP32 at $ip', error: false);
    } catch (e) {
      _setStatus('Connection error: $e', error: true);
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  // â”€â”€ Multi-strategy IP discovery â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  //
  // Strategy 1: network_info_plus gateway IP (works on most devices)
  // Strategy 2: Derive from device IP (x.x.x.1 is almost always the AP)
  // Strategy 3: Try the well-known ESP32 SoftAP default (192.168.4.1)
  // Strategy 4: Scan the /24 subnet for port 81 (slow but reliable fallback)

  Future<String?> _discoverEsp32Ip() async {
    // Give DHCP time to complete
    for (int i = 0; i < 6; i++) {
      await Future.delayed(const Duration(seconds: 1));
      _setStatus('Waiting for network assignmentâ€¦ (${i + 1}/6)');

      // Strategy 1 â€” gateway IP from network_info_plus
      try {
        final gw = await _networkInfo.getWifiGatewayIP();
        if (gw != null && gw.isNotEmpty && gw != '0.0.0.0') {
          if (await _isEsp32(gw)) {
            print('âœ… Found ESP32 via gateway: $gw');
            return gw;
          }
        }
      } catch (_) {}

      // Strategy 2 â€” derive from device IP (replace last octet with .1)
      try {
        final myIp = await _networkInfo.getWifiIP();
        if (myIp != null && myIp.isNotEmpty) {
          final parts = myIp.split('.');
          if (parts.length == 4) {
            final derived = '${parts[0]}.${parts[1]}.${parts[2]}.1';
            if (await _isEsp32(derived)) {
              print('âœ… Found ESP32 via derived IP: $derived');
              return derived;
            }
          }
        }
      } catch (_) {}

      // Strategy 3 â€” well-known ESP32 SoftAP default
      const defaultIp = '192.168.4.1';
      if (await _isEsp32(defaultIp)) {
        print('âœ… Found ESP32 at default IP: $defaultIp');
        return defaultIp;
      }
    }

    // Strategy 4 â€” subnet scan (last resort, runs once)
    _setStatus('Scanning subnet for ESP32â€¦');
    return await _subnetScan();
  }

  /// Returns true if the given IP responds on port 81 (ESP32 WebSocket port).
  Future<bool> _isEsp32(String ip) async {
    try {
      final socket = await Socket.connect(ip, 81,
          timeout: const Duration(milliseconds: 800));
      socket.destroy();
      return true;
    } catch (_) {
      // Also try HTTP /status endpoint as a secondary check
      try {
        final resp = await http
            .get(Uri.parse('http://$ip/status'))
            .timeout(const Duration(milliseconds: 800));
        return resp.statusCode == 200;
      } catch (_) {
        return false;
      }
    }
  }

  /// Scans the 192.168.4.x and 192.168.1.x subnets concurrently.
  Future<String?> _subnetScan() async {
    final subnets = ['192.168.4', '192.168.1'];
    for (final subnet in subnets) {
      final futures = List.generate(
        20, // scan .1 through .20 â€” ESP32 SoftAP always assigns low addresses
        (i) => _isEsp32('$subnet.${i + 1}').then((ok) => ok ? '$subnet.${i + 1}' : null),
      );
      final results = await Future.wait(futures);
      final found = results.firstWhere((r) => r != null, orElse: () => null);
      if (found != null) return found;
    }
    return null;
  }

  // â”€â”€ HTTP data fetch (optional confirmation) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _fetchHttpData(String ip) async {
    try {
      final resp = await http
          .get(Uri.parse('http://$ip/status'))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = OccupancyData.fromJson(jsonDecode(resp.body));
        if (mounted) {
          ref.read(occupancyNotifierProvider.notifier).updateFromWifi(data);
        }
      }
    } catch (_) {
      // HTTP fetch is optional â€” WebSocket will carry data anyway
    }
  }

  // â”€â”€ UI helpers â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _setStatus(String msg, {bool error = false}) {
    if (mounted) {
      setState(() {
        _statusMessage = msg;
        _statusIsError = error;
      });
    }
  }

  // â”€â”€ Build â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        title: Text('WiFi Scanner',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isScanning ? null : _scanWifi,
            tooltip: 'Rescan',
          ),
        ],
      ),
      body: Column(
        children: [
          // â”€â”€ Status banner â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          if (_statusMessage != null)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: _statusIsError
                  ? AppTheme.errorRed.withOpacity(0.15)
                  : AppTheme.successGreen.withOpacity(0.12),
              child: Row(
                children: [
                  Icon(
                    _statusIsError ? Icons.error_outline : Icons.info_outline,
                    size: 18,
                    color: _statusIsError ? AppTheme.errorRed : AppTheme.successGreen,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: _statusIsError ? AppTheme.errorRed : AppTheme.successGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // â”€â”€ Connecting progress â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          if (_isConnecting)
            const LinearProgressIndicator(minHeight: 2),

          // â”€â”€ Scan button â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_isScanning || _isConnecting) ? null : _scanWifi,
                icon: _isScanning
                    ? const SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.wifi_find),
                label: Text(
                  _isScanning ? 'Scanningâ€¦' : 'Scan WiFi Networks',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: AppTheme.primaryBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ),

          // â”€â”€ Network list â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Expanded(
            child: _wifiList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.wifi_off, size: 56, color: Colors.grey[600]),
                        const SizedBox(height: 12),
                        Text(
                          _isScanning ? 'Scanningâ€¦' : 'No networks found',
                          style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 15),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _wifiList.length,
                    itemBuilder: (context, i) => _buildNetworkTile(_wifiList[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildNetworkTile(WifiNetwork wifi) {
    final ssid        = wifi.ssid ?? 'Unknown';
    final isConnected = _connectedSsid == ssid;
    final isEsp       = _isSmartFlowNetwork(ssid);
    final level       = wifi.level ?? -100;
    final signalIcon  = level >= -60
        ? Icons.signal_wifi_4_bar
        : level >= -75
            ? Icons.network_wifi_3_bar
            : Icons.network_wifi_1_bar;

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
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(signalIcon,
                color: isConnected
                    ? AppTheme.successGreen
                    : isEsp
                        ? AppTheme.primaryBlue
                        : Colors.grey,
                size: 28),
            if (isEsp)
              Positioned(
                right: -4, bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.memory, size: 10, color: Colors.white),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(ssid,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: isEsp ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  )),
            ),
            if (isEsp)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('ESP32',
                    style: GoogleFonts.inter(
                        fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
        subtitle: Text(
          isConnected ? 'âœ“ Connected' : '$level dBm',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: isConnected ? AppTheme.successGreen : Colors.grey[500],
          ),
        ),
        trailing: _isConnecting && _connectedSsid == ssid
            ? const SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(
                isConnected ? Icons.check_circle : Icons.arrow_forward_ios,
                color: isConnected ? AppTheme.successGreen : Colors.white38,
                size: isConnected ? 22 : 16,
              ),
        onTap: (_isConnecting || _isScanning)
            ? null
            : () => _showPasswordDialog(ssid, isEsp),
      ),
    );
  }

  void _showPasswordDialog(String ssid, bool isEsp32) {
    final ctrl = TextEditingController(
        text: isEsp32 ? 'smartflow123' : '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Connect to $ssid',
                style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            if (isEsp32)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('SmartFlow ESP32 detected',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppTheme.primaryBlue)),
              ),
          ],
        ),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            labelText: 'Password',
            hintText: isEsp32 ? 'Default: smartflow123' : '',
            border: const OutlineInputBorder(),
          ),
          obscureText: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _connectAndSetup(ssid, ctrl.text.trim());
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }
}
