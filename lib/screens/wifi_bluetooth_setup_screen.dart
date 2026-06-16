import 'package:flutter/material.dart';
import 'package:wifi_iot/wifi_iot.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class WifiBluetoothSetupScreen extends StatefulWidget {
  const WifiBluetoothSetupScreen({super.key});

  @override
  State<WifiBluetoothSetupScreen> createState() => _WifiBluetoothSetupScreenState();
}

class _WifiBluetoothSetupScreenState extends State<WifiBluetoothSetupScreen> {
  List<WifiNetwork> wifiList = [];
  List<BluetoothDevice> bluetoothList = [];
  bool scanningWifi = false;
  bool scanningBluetooth = false;

  Future<void> scanWiFi() async {
    setState(() => scanningWifi = true);
    try {
      await Permission.locationWhenInUse.request();
      List<WifiNetwork> networks = await WiFiForIoTPlugin.loadWifiList();
      setState(() => wifiList = networks);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("WiFi scan failed: $e")));
    }
    setState(() => scanningWifi = false);
  }

  Future<void> scanBluetooth() async {
    setState(() => scanningBluetooth = true);
    try {
      await Permission.bluetoothScan.request();
      await Permission.bluetoothConnect.request();
      FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
      FlutterBluePlus.scanResults.listen((results) {
        setState(() => bluetoothList = results.map((r) => r.device).toList());
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Bluetooth scan failed")));
    }
    setState(() => scanningBluetooth = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WiFi & Bluetooth Setup')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton.icon(
              onPressed: scanWiFi,
              icon: const Icon(Icons.wifi),
              label: Text(scanningWifi ? "Scanning WiFi..." : "Scan WiFi Networks"),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: wifiList.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(wifiList[i].ssid ?? "Unknown"),
                  onTap: () => _showPasswordDialog(wifiList[i].ssid ?? ""),
                ),
              ),
            ),
            const Divider(height: 40),
            ElevatedButton.icon(
              onPressed: scanBluetooth,
              icon: const Icon(Icons.bluetooth),
              label: Text(scanningBluetooth ? "Scanning Bluetooth..." : "Scan Bluetooth Devices"),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: bluetoothList.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(bluetoothList[i].name.isNotEmpty ? bluetoothList[i].name : "Unknown Device"),
                  subtitle: Text(bluetoothList[i].id.toString()),
                  onTap: () => _connectBluetooth(bluetoothList[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPasswordDialog(String ssid) {
    final passwordController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Connect to $ssid"),
        content: TextField(
          controller: passwordController,
          decoration: const InputDecoration(labelText: "Password"),
          obscureText: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("Connecting to $ssid...")),
              );
              // Here you can send to ESP32 if needed
            },
            child: const Text("Connect"),
          ),
        ],
      ),
    );
  }

  void _connectBluetooth(BluetoothDevice device) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Connecting to ${device.name}...")),
    );
  }
}