import 'dart:io';
import 'package:csv/csv.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

import '../models/occupancy_data.dart';
import '../services/database_service.dart';
import '../services/analytics_service.dart';

class ExportService {
  final _dbService = DatabaseService.instance;
  final _analyticsService = AnalyticsService();

  /// Request storage permission
  static Future<bool> _requestPermission() async {
    final status = await Permission.storage.request();
    return status.isGranted;
  }

  /// Export data to CSV format with enhanced details
  Future<File?> exportToCSV({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (!await _requestPermission()) return null;

    final data = await _dbService.getOccupancyHistory(
      startTime: startDate,
      endTime: endDate,
    );

    if (data.isEmpty) {
      throw Exception('No data available for export');
    }

    // Create CSV rows
    List<List<dynamic>> rows = [
      [
        'Timestamp',
        'Date',
        'Time',
        'Current Count',
        'Max Capacity',
        'Occupancy %',
        'Flow Rate (PPM)',
        'Status',
        'Gate Mode',
        'Device Name',
        'WiFi RSSI',
      ]
    ];

    for (final record in data) {
      final timestamp = DateTime.fromMillisecondsSinceEpoch(record['timestamp'] as int);
      final currentCount = record['current_count'] as int;
      final maxCapacity = record['max_capacity'] as int;
      final occupancyRate = (currentCount / maxCapacity * 100).toStringAsFixed(1);

      rows.add([
        DateFormat('yyyy-MM-dd HH:mm:ss').format(timestamp),
        DateFormat('yyyy-MM-dd').format(timestamp),
        DateFormat('HH:mm:ss').format(timestamp),
        currentCount,
        maxCapacity,
        occupancyRate,
        record['flow_rate_ppm'],
        record['status'],
        record['gate_mode'],
        record['device_name'],
        record['wifi_rssi'] ?? 'N/A',
      ]);
    }

    // Convert to CSV string
    String csv = const ListToCsvConverter().convert(rows);

    // Save to file
    final directory = await getApplicationDocumentsDirectory();
    final fileName = 'smartflow_export_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv';
    final file = File('${directory.path}/$fileName');
    await file.writeAsString(csv);

    return file;
  }

  /// Export data to PDF report with statistics
  Future<File?> exportToPDF({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (!await _requestPermission()) return null;

    final pdf = pw.Document();
    
    // Get data
    final data = await _dbService.getOccupancyHistory(
      startTime: startDate,
      endTime: endDate,
      limit: 100,
    );

    if (data.isEmpty) {
      throw Exception('No data available for export');
    }

    // Get statistics
    final stats = await _analyticsService.getStatistics(
      startTime: startDate,
      endTime: endDate,
    );

    final dateRange = startDate != null && endDate != null
        ? '${DateFormat('MMM d, y').format(startDate)} - ${DateFormat('MMM d, y').format(endDate)}'
        : 'All Time';

    // Build PDF
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          // Header
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'SmartFlow Analytics Report',
                  style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  'Period: $dateRange',
                  style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
                pw.Text(
                  'Generated: ${DateFormat('MMM d, y HH:mm').format(DateTime.now())}',
                  style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
          
          pw.SizedBox(height: 20),
          
          // Statistics Summary
          pw.Header(level: 1, text: 'Statistical Summary'),
          pw.SizedBox(height: 10),
          
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              _buildPdfRow('Mean Occupancy', stats['mean'].toStringAsFixed(1), true),
              _buildPdfRow('Median', stats['median'].toStringAsFixed(1), false),
              _buildPdfRow('Standard Deviation', stats['std_dev'].toStringAsFixed(2), true),
              _buildPdfRow('Minimum', stats['min'].toString(), false),
              _buildPdfRow('Maximum', stats['max'].toString(), true),
              _buildPdfRow('Range', stats['range'].toString(), false),
              _buildPdfRow('Data Points', stats['count'].toString(), true),
            ],
          ),
          
          pw.SizedBox(height: 20),
          
          // Recent Data
          pw.Header(level: 1, text: 'Recent Occupancy Data'),
          pw.SizedBox(height: 10),
          
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  _buildPdfCell('Timestamp', true),
                  _buildPdfCell('Count', true),
                  _buildPdfCell('Capacity', true),
                  _buildPdfCell('Status', true),
                ],
              ),
              ...data.take(20).map((record) {
                final timestamp = DateTime.fromMillisecondsSinceEpoch(record['timestamp'] as int);
                return pw.TableRow(
                  children: [
                    _buildPdfCell(DateFormat('MMM d, HH:mm').format(timestamp), false),
                    _buildPdfCell(record['current_count'].toString(), false),
                    _buildPdfCell(record['max_capacity'].toString(), false),
                    _buildPdfCell(record['status'].toString(), false),
                  ],
                );
              }).toList(),
            ],
          ),
          
          pw.SizedBox(height: 20),
          
          // Footer
          pw.Footer(
            title: pw.Text(
              'SmartFlow - Intelligent Monitoring. Predictive Analytics.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
            ),
          ),
        ],
      ),
    );

    // Save to file
    final directory = await getApplicationDocumentsDirectory();
    final fileName = 'smartflow_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(await pdf.save());

    return file;
  }

  pw.TableRow _buildPdfRow(String label, String value, bool isShaded) {
    return pw.TableRow(
      decoration: isShaded ? const pw.BoxDecoration(color: PdfColors.grey100) : null,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(value),
        ),
      ],
    );
  }

  pw.Widget _buildPdfCell(String text, bool isHeader) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontSize: isHeader ? 10 : 9,
        ),
      ),
    );
  }

  /// Share exported file
  Future<void> shareFile(File file) async {
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'SmartFlow Export - ${DateFormat('MMM d, y').format(DateTime.now())}',
    );
  }

  /// Legacy export methods for backward compatibility
  static Future<File?> exportCSV(List<OccupancyData> data) async {
    if (!await _requestPermission()) return null;

    List<List<dynamic>> rows = [];

    rows.add([
      "Device",
      "Current Count",
      "Max Capacity",
      "Flow Rate (PPM)",
      "Status"
    ]);

    for (var d in data) {
      rows.add([
        d.deviceName,
        d.currentCount,
        d.maxCapacity,
        d.flowRatePpm,
        d.status,
      ]);
    }

    String csv = const ListToCsvConverter().convert(rows);

    final dir = await getExternalStorageDirectory();
    final file = File("${dir!.path}/smartflow_report.csv");

    await file.writeAsString(csv);

    return file;
  }

  static Future<File?> exportPDF(List<OccupancyData> data) async {
    if (!await _requestPermission()) return null;

    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                "SmartFlow Report",
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 20),

              pw.Table.fromTextArray(
                headers: [
                  "Device",
                  "Current",
                  "Max",
                  "PPM",
                  "Status"
                ],
                data: data.map((d) {
                  return [
                    d.deviceName,
                    d.currentCount,
                    d.maxCapacity,
                    d.flowRatePpm.toStringAsFixed(1),
                    d.status,
                  ];
                }).toList(),
              ),
            ],
          );
        },
      ),
    );

    final dir = await getExternalStorageDirectory();
    final file = File("${dir!.path}/smartflow_report.pdf");

    await file.writeAsBytes(await pdf.save());

    return file;
  }
}
