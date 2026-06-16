import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/device_manager_service.dart';
import '../models/device_model.dart';
import '../core/theme.dart';

class DeviceManagerScreen extends ConsumerStatefulWidget {
  const DeviceManagerScreen({super.key});

  @override
  ConsumerState<DeviceManagerScreen> createState() => _DeviceManagerScreenState();
}

class _DeviceManagerScreenState extends ConsumerState<DeviceManagerScreen> {
  @override
  Widget build(BuildContext context) {
    final deviceManager = ref.watch(deviceManagerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Device Manager', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddDeviceDialog(context, deviceManager),
            tooltip: 'Add device',
          ),
        ],
      ),
      body: StreamBuilder<List<DeviceModel>>(
        stream: deviceManager.devicesStream,
        initialData: deviceManager.devices,
        builder: (context, snapshot) {
          final devices = snapshot.data ?? [];
          if (devices.isEmpty) return _buildEmptyState(context, deviceManager);
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: devices.length,
            itemBuilder: (context, index) =>
                _buildDeviceCard(context, devices[index], deviceManager),
          );
        },
      ),
    );
  }

  // â”€â”€ Empty state â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _buildEmptyState(BuildContext context, DeviceManagerService dm) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.devices_other, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 20),
          Text('No devices added',
              style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text('Add your first SmartFlow device',
              style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[500])),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _showAddDeviceDialog(context, dm),
            icon: const Icon(Icons.add),
            label: const Text('Add Device'),
          ),
        ],
      ),
    );
  }

  // â”€â”€ Device card â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _buildDeviceCard(BuildContext context, DeviceModel device, DeviceManagerService dm) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => dm.setActiveDevice(device.deviceId),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: device.isActive ? Border.all(color: AppTheme.primaryBlue, width: 2) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // â”€â”€ Header row â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: device.statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.router, color: device.statusColor, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(device.deviceName,
                                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                            if (device.isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryBlue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text('ACTIVE',
                                    style: GoogleFonts.inter(
                                        fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.primaryBlue)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(device.location,
                            style: GoogleFonts.inter(fontSize: 13, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        child: const ListTile(
                          leading: Icon(Icons.edit_outlined),
                          title: Text('Edit Connection'),
                          contentPadding: EdgeInsets.zero,
                        ),
                        onTap: () => Future.delayed(Duration.zero,
                            () => _showEditDeviceDialog(context, device, dm)),
                      ),
                      PopupMenuItem(
                        child: const ListTile(
                          leading: Icon(Icons.badge_outlined),
                          title: Text('Configure Device ID'),
                          contentPadding: EdgeInsets.zero,
                        ),
                        onTap: () => Future.delayed(Duration.zero,
                            () => _showConfigureIdentityDialog(context, device, dm)),
                      ),
                      PopupMenuItem(
                        child: ListTile(
                          leading: Icon(Icons.delete_outline, color: AppTheme.errorRed),
                          title: Text('Delete', style: TextStyle(color: AppTheme.errorRed)),
                          contentPadding: EdgeInsets.zero,
                        ),
                        onTap: () => Future.delayed(Duration.zero,
                            () => _confirmDelete(context, device, dm)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // â”€â”€ Status chips â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _infoChip(Icons.circle, device.statusText, device.statusColor),
                  _infoChip(Icons.wifi, device.connectionQuality,
                      device.wifiRssi != null && device.wifiRssi! >= -60
                          ? AppTheme.successGreen
                          : AppTheme.warningOrange),
                  _infoChip(Icons.lan_outlined, device.ipAddress, AppTheme.primaryBlue),
                  if (device.esp32DeviceId != null)
                    _infoChip(Icons.fingerprint, device.esp32DeviceId!, AppTheme.accentPurple),
                ],
              ),

              // â”€â”€ ESP32 identity banner (shown when connected) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              if (device.isConnected && device.esp32DeviceId != null) ...[
                const SizedBox(height: 12),
                _buildIdentityBanner(device, isDark),
              ],

              // â”€â”€ Live stats â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              if (device.latestData != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStat('Count', device.latestData!.currentCount.toString()),
                      _buildStat('Capacity', device.latestData!.maxCapacity.toString()),
                      _buildStat('Flow', '${device.latestData!.flowRatePpm.toStringAsFixed(1)} PPM'),
                    ],
                  ),
                ),
              ],

              // â”€â”€ Configure identity button (prominent when connected) â”€â”€â”€â”€â”€â”€
              if (device.isConnected) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showConfigureIdentityDialog(context, device, dm),
                    icon: const Icon(Icons.badge_outlined, size: 18),
                    label: Text(
                      device.esp32DeviceId == null
                          ? 'Configure Device Identity on ESP32'
                          : 'Update Device Identity on ESP32',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryBlue,
                      side: BorderSide(color: AppTheme.primaryBlue.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // â”€â”€ ESP32 identity banner â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _buildIdentityBanner(DeviceModel device, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.accentPurple.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.accentPurple.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.memory, size: 14, color: AppTheme.accentPurple),
              const SizedBox(width: 6),
              Text('ESP32 Identity (live from device)',
                  style: GoogleFonts.inter(
                      fontSize: 11, fontWeight: FontWeight.w700,
                      color: AppTheme.accentPurple, letterSpacing: 0.3)),
            ],
          ),
          const SizedBox(height: 8),
          _identityRow('Device ID', device.esp32DeviceId ?? 'â€”'),
          const SizedBox(height: 4),
          _identityRow('Device Name', device.esp32DeviceName ?? 'â€”'),
          const SizedBox(height: 4),
          _identityRow('Location', device.esp32Location ?? 'â€”'),
        ],
      ),
    );
  }

  Widget _identityRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(label,
              style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w500)),
        ),
        Expanded(
          child: Text(value,
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  // â”€â”€ Shared helpers â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  Widget _buildStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
        Text(label, style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[600])),
      ],
    );
  }

  // â”€â”€ Add device dialog â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _showAddDeviceDialog(BuildContext context, DeviceManagerService dm) {
    final deviceIdCtrl   = TextEditingController(text: 'SF-001');
    final deviceNameCtrl = TextEditingController(text: 'Main Entrance');
    final locationCtrl   = TextEditingController(text: 'Building A - Floor 1');
    final ipCtrl         = TextEditingController(text: '192.168.4.1');
    final portCtrl       = TextEditingController(text: '81');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add Device', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dialogField(deviceIdCtrl,   'Device ID',   'SF-001'),
              _dialogField(deviceNameCtrl, 'Device Name', 'Main Entrance'),
              _dialogField(locationCtrl,   'Location',    'Building A - Floor 1'),
              _dialogField(ipCtrl,         'IP Address',  '192.168.4.1'),
              _dialogField(portCtrl,       'Port',        '81', numeric: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (deviceIdCtrl.text.isNotEmpty &&
                  deviceNameCtrl.text.isNotEmpty &&
                  ipCtrl.text.isNotEmpty) {
                dm.addDevice(
                  deviceId:   deviceIdCtrl.text.trim(),
                  deviceName: deviceNameCtrl.text.trim(),
                  location:   locationCtrl.text.trim(),
                  ipAddress:  ipCtrl.text.trim(),
                  port:       int.tryParse(portCtrl.text) ?? 81,
                );
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Device added')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  // â”€â”€ Edit connection dialog â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _showEditDeviceDialog(BuildContext context, DeviceModel device, DeviceManagerService dm) {
    final deviceNameCtrl = TextEditingController(text: device.deviceName);
    final locationCtrl   = TextEditingController(text: device.location);
    final ipCtrl         = TextEditingController(text: device.ipAddress);
    final portCtrl       = TextEditingController(text: device.port.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit Connection', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dialogField(deviceNameCtrl, 'Device Name', ''),
              _dialogField(locationCtrl,   'Location',    ''),
              _dialogField(ipCtrl,         'IP Address',  ''),
              _dialogField(portCtrl,       'Port',        '81', numeric: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              dm.updateDevice(
                device.deviceId,
                deviceName: deviceNameCtrl.text.trim(),
                location:   locationCtrl.text.trim(),
                ipAddress:  ipCtrl.text.trim(),
                port:       int.tryParse(portCtrl.text),
              );
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Device updated')),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // â”€â”€ Configure identity dialog (pushes to ESP32) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _showConfigureIdentityDialog(
      BuildContext context, DeviceModel device, DeviceManagerService dm) {
    // Pre-fill with whatever the ESP32 last reported, falling back to app-side values
    final idCtrl   = TextEditingController(text: device.esp32DeviceId   ?? device.deviceId);
    final nameCtrl = TextEditingController(text: device.esp32DeviceName ?? device.deviceName);
    final locCtrl  = TextEditingController(text: device.esp32Location   ?? device.location);

    bool isSending = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.accentPurple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.badge_outlined, color: AppTheme.accentPurple, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Configure Device Identity',
                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('Writes to ESP32 flash memory',
                        style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[500])),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info banner
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.primaryBlue.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: AppTheme.primaryBlue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'These values are saved to the ESP32\'s flash and persist across reboots.',
                          style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primaryBlue),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Device ID field
                _labeledField(
                  controller: idCtrl,
                  label: 'Device ID',
                  hint: 'SF-001',
                  icon: Icons.fingerprint,
                  helperText: 'Unique identifier (e.g. SF-001, SF-002)',
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-_]')),
                    LengthLimitingTextInputFormatter(20),
                  ],
                ),
                const SizedBox(height: 14),

                // Device Name field
                _labeledField(
                  controller: nameCtrl,
                  label: 'Device Name',
                  hint: 'Main Entrance',
                  icon: Icons.label_outline,
                  helperText: 'Human-readable name shown in reports',
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
                ),
                const SizedBox(height: 14),

                // Location field
                _labeledField(
                  controller: locCtrl,
                  label: 'Location',
                  hint: 'Building A - Floor 1',
                  icon: Icons.location_on_outlined,
                  helperText: 'Physical location of this device',
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                ),

                // Connection status warning
                if (!device.isConnected) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.warningOrange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.warningOrange.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_outlined, size: 16, color: AppTheme.warningOrange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Device is offline. Connect first to push identity.',
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.warningOrange),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSending ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: (isSending || !device.isConnected)
                  ? null
                  : () async {
                      if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;

                      setDialogState(() => isSending = true);

                      final success = await dm.configureDeviceIdentity(
                        deviceId:      device.deviceId,
                        esp32DeviceId: idCtrl.text.trim(),
                        esp32Name:     nameCtrl.text.trim(),
                        esp32Location: locCtrl.text.trim(),
                      );

                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(success
                                ? 'âœ… Identity sent to ESP32 and saved to flash'
                                : 'âŒ Failed to send â€” device may be offline'),
                            backgroundColor: success ? AppTheme.successGreen : AppTheme.errorRed,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        );
                      }
                    },
              icon: isSending
                  ? const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(isSending ? 'Sendingâ€¦' : 'Push to ESP32',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // â”€â”€ Delete confirmation â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _confirmDelete(BuildContext context, DeviceModel device, DeviceManagerService dm) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Device', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: Text('Are you sure you want to delete "${device.deviceName}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              dm.removeDevice(device.deviceId);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Device deleted')),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // â”€â”€ Form helpers â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _dialogField(TextEditingController ctrl, String label, String hint,
      {bool numeric = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _labeledField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? helperText,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextField(
      controller: controller,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helperText,
        prefixIcon: Icon(icon, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        isDense: true,
      ),
    );
  }
}
