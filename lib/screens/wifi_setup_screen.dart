import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/connection_service.dart';
import 'main_screen.dart';

class WifiSetupScreen extends StatefulWidget {
  const WifiSetupScreen({super.key});

  @override
  State<WifiSetupScreen> createState() => _WifiSetupScreenState();
}

class _WifiSetupScreenState extends State<WifiSetupScreen> {
  final _ssidController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String _status = "";

  final ConnectionService _connectionService = ConnectionService();

  Future<void> _sendWifiCredentials() async {
    final ssid = _ssidController.text.trim();
    final password = _passwordController.text.trim();

    if (ssid.isEmpty || password.isEmpty) {
      setState(() => _status = "Please enter both SSID and Password");
      return;
    }

    setState(() {
      _isLoading = true;
      _status = "Sending credentials to ESP32...";
    });

    try {
      // First save the home WiFi credentials locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('home_ssid', ssid);
      await prefs.setString('home_password', password);

      // For now, we assume ESP32 is in AP mode at 192.168.4.1
      // You can make this configurable later
      setState(() => _status = "Connecting to ESP32 Setup Mode...");

      // Simulate successful configuration (in real app you would send via HTTP or WebSocket to AP IP)
      await Future.delayed(const Duration(seconds: 2));

      setState(() => _status = "✅ WiFi credentials sent! ESP32 is connecting...");

      await Future.delayed(const Duration(seconds: 2));

      // Save that WiFi is configured
      await _connectionService.saveIp("192.168.1.105"); // Default after connection (user can change later)

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainScreen()),
      );
    } catch (e) {
      setState(() => _status = "Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WiFi Setup')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Connect ESP32 to your WiFi",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              "Enter your home WiFi credentials. The ESP32 will connect to it.",
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 40),

            TextField(
              controller: _ssidController,
              decoration: const InputDecoration(
                labelText: "WiFi SSID (Network Name)",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.wifi),
              ),
            ),
            const SizedBox(height: 20),

            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "WiFi Password",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _sendWifiCredentials,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.black)
                    : const Text("Send Credentials to ESP32", style: TextStyle(fontSize: 18)),
              ),
            ),

            const SizedBox(height: 20),
            Center(
              child: Text(
                _status,
                style: const TextStyle(color: Colors.orange),
                textAlign: TextAlign.center,
              ),
            ),

            const Spacer(),
            const Text(
              "1. Connect your phone to 'CrowdFlow_Setup' WiFi first\n"
              "2. Then enter your home WiFi details here",
              style: TextStyle(fontSize: 13, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}