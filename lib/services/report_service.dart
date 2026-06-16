import 'dart:io';
import 'dart:math';
import 'package:csv/csv.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import '../services/database_service.dart';
import '../services/analytics_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Lightweight date range (avoids importing Flutter's material DateTimeRange
// into a pure-Dart service file)
// ─────────────────────────────────────────────────────────────────────────────
class ReportDateRange {
  final DateTime start;
  final DateTime end;
  const ReportDateRange({required this.start, required this.end});
}

// ─────────────────────────────────────────────────────────────────────────────
// Report type enum
// ─────────────────────────────────────────────────────────────────────────────
enum ReportType {
  daily,
  weekly,
  monthly,
  custom,
}

enum ReportFormat {
  pdf,
  csv,
}

// ─────────────────────────────────────────────────────────────────────────────
// Result model returned to the UI
// ─────────────────────────────────────────────────────────────────────────────
class ReportResult {
  final bool success;
  final String? filePath;
  final String? fileName;
  final String? errorMessage;
  final int recordCount;
  final ReportFormat format;

  const ReportResult({
    required this.success,
    this.filePath,
    this.fileName,
    this.errorMessage,
    this.recordCount = 0,
    required this.format,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// ReportService — generates comprehensive stakeholder reports
// ─────────────────────────────────────────────────────────────────────────────
class ReportService {
  static final ReportService instance = ReportService._();
  ReportService._();

  final _db = DatabaseService.instance;
  final _analytics = AnalyticsService();

  // ── Permission helpers ────────────────────────────────────────────────────

  /// Requests the permissions needed to write to device storage.
  /// On Android 13+ (API 33+) READ_MEDIA_* replaces READ_EXTERNAL_STORAGE.
  static Future<bool> requestStoragePermission() async {
    if (Platform.isAndroid) {
      // Android 13+ uses granular media permissions
      final photos = await Permission.photos.status;
      final videos = await Permission.videos.status;
      final audio  = await Permission.audio.status;

      if (photos.isGranted && videos.isGranted && audio.isGranted) return true;

      // Try legacy storage first (covers < API 33)
      final storage = await Permission.storage.request();
      if (storage.isGranted) return true;

      // Request granular permissions for API 33+
      final results = await [
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ].request();

      return results.values.every((s) => s.isGranted || s.isLimited);
    }
    return true; // iOS / other platforms
  }

  /// Returns the directory where reports are saved.
  /// Uses the app's external files directory so files are visible in
  /// the device's file manager under Android/data/com.smartflow.app/files/Reports/
  Future<Directory> _getReportsDirectory() async {
    Directory base;
    if (Platform.isAndroid) {
      final ext = await getExternalStorageDirectory();
      base = ext ?? await getApplicationDocumentsDirectory();
    } else {
      base = await getApplicationDocumentsDirectory();
    }
    final reportsDir = Directory('${base.path}/SmartFlow_Reports');
    if (!await reportsDir.exists()) {
      await reportsDir.create(recursive: true);
    }
    return reportsDir;
  }

  // ── Date range helpers ────────────────────────────────────────────────────

  static ReportDateRange rangeForType(ReportType type, {ReportDateRange? custom}) {
    final now = DateTime.now();
    switch (type) {
      case ReportType.daily:
        final start = DateTime(now.year, now.month, now.day);
        return ReportDateRange(start: start, end: now);
      case ReportType.weekly:
        final start = now.subtract(const Duration(days: 7));
        return ReportDateRange(start: start, end: now);
      case ReportType.monthly:
        final start = DateTime(now.year, now.month - 1, now.day);
        return ReportDateRange(start: start, end: now);
      case ReportType.custom:
        return custom ?? ReportDateRange(start: now.subtract(const Duration(days: 7)), end: now);
    }
  }

  // ── Main entry points ─────────────────────────────────────────────────────

  Future<ReportResult> generateReport({
    required ReportType type,
    required ReportFormat format,
    ReportDateRange? customRange,
  }) async {
    final hasPermission = await requestStoragePermission();
    if (!hasPermission) {
      return const ReportResult(
        success: false,
        errorMessage: 'Storage permission denied. Please grant storage access in app settings.',
        format: ReportFormat.pdf,
      );
    }

    final range = rangeForType(type, custom: customRange);

    try {
      if (format == ReportFormat.pdf) {
        return await _generatePdfReport(type: type, range: range);
      } else {
        return await _generateCsvReport(type: type, range: range);
      }
    } catch (e) {
      return ReportResult(
        success: false,
        errorMessage: 'Report generation failed: $e',
        format: format,
      );
    }
  }

  // ── PDF report ────────────────────────────────────────────────────────────

  Future<ReportResult> _generatePdfReport({
    required ReportType type,
    required ReportDateRange range,
  }) async {
    // Fetch all data in parallel
    final occupancyFuture = _db.getOccupancyHistory(
      startTime: range.start,
      endTime: range.end,
    );
    final alertsFuture = _db.getAlerts();
    final statsFuture = _analytics.getStatistics(
      startTime: range.start,
      endTime: range.end,
    );
    final peaksFuture = _analytics.getPeakHours();
    final anomaliesFuture = _analytics.detectAnomalies();

    final occupancy  = await occupancyFuture;
    final alerts     = await alertsFuture;
    final stats      = await statsFuture;
    final peaks      = await peaksFuture;
    final anomalies  = await anomaliesFuture;

    final pdf = pw.Document(
      title: 'SmartFlow Report',
      author: 'SmartFlow v2.0',
    );

    final dateFormatter  = DateFormat('MMM d, y');
    final timeFormatter  = DateFormat('HH:mm');
    final stampFormatter = DateFormat('MMM d, y HH:mm');

    final periodLabel = '${dateFormatter.format(range.start)} – ${dateFormatter.format(range.end)}';
    final generatedAt = stampFormatter.format(DateTime.now());
    final typeName    = _reportTypeName(type);

    // ── Cover / summary page ─────────────────────────────────────────────
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (ctx) => _pdfHeader(typeName, periodLabel, generatedAt),
        footer: (ctx) => _pdfFooter(ctx),
        build: (ctx) => [
          // ── Executive summary ──────────────────────────────────────────
          _pdfSectionTitle('Executive Summary'),
          pw.SizedBox(height: 8),
          _pdfSummaryTable(stats, occupancy, alerts),
          pw.SizedBox(height: 20),

          // ── Occupancy statistics ───────────────────────────────────────
          _pdfSectionTitle('Occupancy Statistics'),
          pw.SizedBox(height: 8),
          _pdfStatsTable(stats),
          pw.SizedBox(height: 20),

          // ── Peak hours ─────────────────────────────────────────────────
          if (peaks.isNotEmpty) ...[
            _pdfSectionTitle('Peak Hours Analysis'),
            pw.SizedBox(height: 8),
            _pdfPeakHoursTable(peaks),
            pw.SizedBox(height: 20),
          ],

          // ── Anomalies ──────────────────────────────────────────────────
          if (anomalies.isNotEmpty) ...[
            _pdfSectionTitle('Detected Anomalies'),
            pw.SizedBox(height: 8),
            _pdfAnomaliesTable(anomalies, timeFormatter),
            pw.SizedBox(height: 20),
          ],

          // ── Alert summary ──────────────────────────────────────────────
          _pdfSectionTitle('Alert Summary'),
          pw.SizedBox(height: 8),
          _pdfAlertSummary(alerts, stampFormatter),
          pw.SizedBox(height: 20),

          // ── Occupancy log (up to 50 rows) ──────────────────────────────
          if (occupancy.isNotEmpty) ...[
            _pdfSectionTitle('Occupancy Log (latest ${occupancy.take(50).length} records)'),
            pw.SizedBox(height: 8),
            _pdfOccupancyTable(occupancy.take(50).toList(), stampFormatter),
          ],
        ],
      ),
    );

    // Save
    final dir      = await _getReportsDirectory();
    final fileName = 'SmartFlow_${typeName}_Report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
    final file     = File('${dir.path}/$fileName');
    await file.writeAsBytes(await pdf.save());

    return ReportResult(
      success: true,
      filePath: file.path,
      fileName: fileName,
      recordCount: occupancy.length,
      format: ReportFormat.pdf,
    );
  }

  // ── CSV report ────────────────────────────────────────────────────────────

  Future<ReportResult> _generateCsvReport({
    required ReportType type,
    required ReportDateRange range,
  }) async {
    final occupancy = await _db.getOccupancyHistory(
      startTime: range.start,
      endTime: range.end,
    );
    final alerts = await _db.getAlerts();
    final stats  = await _analytics.getStatistics(
      startTime: range.start,
      endTime: range.end,
    );

    final df = DateFormat('yyyy-MM-dd HH:mm:ss');

    // ── Sheet 1: Occupancy log ─────────────────────────────────────────────
    final occupancyRows = <List<dynamic>>[
      ['=== SmartFlow ${_reportTypeName(type)} Report ==='],
      ['Generated', DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())],
      ['Period', '${df.format(range.start)} to ${df.format(range.end)}'],
      [],
      ['--- STATISTICAL SUMMARY ---'],
      ['Metric', 'Value'],
      ['Total Records', stats['count'] ?? 0],
      ['Mean Occupancy', (stats['mean'] as double? ?? 0).toStringAsFixed(2)],
      ['Median Occupancy', (stats['median'] as double? ?? 0).toStringAsFixed(2)],
      ['Std Deviation', (stats['std_dev'] as double? ?? 0).toStringAsFixed(2)],
      ['Min Occupancy', stats['min'] ?? 0],
      ['Max Occupancy', stats['max'] ?? 0],
      ['Variance', (stats['variance'] as double? ?? 0).toStringAsFixed(2)],
      [],
      ['--- OCCUPANCY LOG ---'],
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
        'WiFi RSSI (dBm)',
      ],
    ];

    for (final r in occupancy) {
      final ts = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int);
      final count = r['current_count'] as int;
      final cap   = r['max_capacity'] as int;
      occupancyRows.add([
        df.format(ts),
        DateFormat('yyyy-MM-dd').format(ts),
        DateFormat('HH:mm:ss').format(ts),
        count,
        cap,
        cap > 0 ? (count / cap * 100).toStringAsFixed(1) : '0.0',
        (r['flow_rate_ppm'] as num?)?.toStringAsFixed(2) ?? '0.00',
        r['status'] ?? '',
        r['gate_mode'] ?? '',
        r['device_name'] ?? '',
        r['wifi_rssi'] ?? 'N/A',
      ]);
    }

    // ── Sheet 2: Alerts ────────────────────────────────────────────────────
    occupancyRows.addAll([
      [],
      ['--- ALERTS LOG ---'],
      ['Timestamp', 'Level', 'Message', 'Acknowledged'],
    ]);

    for (final a in alerts) {
      final ts = DateTime.fromMillisecondsSinceEpoch(a['timestamp'] as int);
      occupancyRows.add([
        df.format(ts),
        a['level'] ?? '',
        a['message'] ?? '',
        (a['acknowledged'] as int? ?? 0) == 1 ? 'Yes' : 'No',
      ]);
    }

    final csv      = const ListToCsvConverter().convert(occupancyRows);
    final dir      = await _getReportsDirectory();
    final typeName = _reportTypeName(type);
    final fileName = 'SmartFlow_${typeName}_Report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv';
    final file     = File('${dir.path}/$fileName');
    await file.writeAsString(csv);

    return ReportResult(
      success: true,
      filePath: file.path,
      fileName: fileName,
      recordCount: occupancy.length,
      format: ReportFormat.csv,
    );
  }

  // ── Share / open helpers ──────────────────────────────────────────────────

  Future<void> shareReport(ReportResult result) async {
    if (result.filePath == null) return;
    await Share.shareXFiles(
      [XFile(result.filePath!)],
      subject: 'SmartFlow Report – ${DateFormat('MMM d, y').format(DateTime.now())}',
    );
  }

  Future<void> openReport(ReportResult result) async {
    if (result.filePath == null) return;
    await OpenFile.open(result.filePath!);
  }

  // ── List saved reports ────────────────────────────────────────────────────

  Future<List<FileSystemEntity>> listSavedReports() async {
    final dir = await _getReportsDirectory();
    if (!await dir.exists()) return [];
    final files = dir.listSync()
      ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files;
  }

  Future<void> deleteReport(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) await file.delete();
  }

  // ── PDF widget builders ───────────────────────────────────────────────────

  pw.Widget _pdfHeader(String type, String period, String generated) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 12),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.blueGrey300, width: 1)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'SmartFlow — $type Report',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Period: $period',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('Generated:', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
              pw.Text(generated, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfFooter(pw.Context ctx) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.blueGrey200, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'SmartFlow v2.0 — Intelligent Monitoring. Predictive Analytics.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
          ),
          pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfSectionTitle(String title) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: const pw.BoxDecoration(
        color: PdfColors.blue50,
        border: pw.Border(left: pw.BorderSide(color: PdfColors.blue700, width: 3)),
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 13,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.blue900,
        ),
      ),
    );
  }

  pw.Widget _pdfSummaryTable(
    Map<String, dynamic> stats,
    List<Map<String, dynamic>> occupancy,
    List<Map<String, dynamic>> alerts,
  ) {
    final criticalAlerts = alerts.where((a) => (a['level'] as String?)?.toLowerCase() == 'critical').length;
    final highAlerts     = alerts.where((a) => (a['level'] as String?)?.toLowerCase() == 'high').length;
    final unacked        = alerts.where((a) => (a['acknowledged'] as int? ?? 0) == 0).length;

    int peakCount = 0;
    if (occupancy.isNotEmpty) {
      peakCount = occupancy.map((r) => r['current_count'] as int).reduce(max);
    }

    double avgOccPct = 0;
    if (occupancy.isNotEmpty) {
      final cap = (occupancy.first['max_capacity'] as int?) ?? 1;
      avgOccPct = (stats['mean'] as double? ?? 0) / cap * 100;
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.blueGrey100),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(1),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(1),
      },
      children: [
        _pdfTableHeaderRow(['Metric', 'Value', 'Metric', 'Value']),
        _pdfTableRow(['Total Data Points', '${stats['count'] ?? 0}', 'Peak Occupancy', '$peakCount'], false),
        _pdfTableRow(['Avg Occupancy %', '${avgOccPct.toStringAsFixed(1)}%', 'Total Alerts', '${alerts.length}'], true),
        _pdfTableRow(['Critical Alerts', '$criticalAlerts', 'High Alerts', '$highAlerts'], false),
        _pdfTableRow(['Unacknowledged', '$unacked', 'Records Analysed', '${occupancy.length}'], true),
      ],
    );
  }

  pw.Widget _pdfStatsTable(Map<String, dynamic> stats) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.blueGrey100),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(1.5),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(1.5),
      },
      children: [
        _pdfTableHeaderRow(['Statistic', 'Value', 'Statistic', 'Value']),
        _pdfTableRow(['Mean', (stats['mean'] as double? ?? 0).toStringAsFixed(2), 'Median', (stats['median'] as double? ?? 0).toStringAsFixed(2)], false),
        _pdfTableRow(['Std Deviation', (stats['std_dev'] as double? ?? 0).toStringAsFixed(2), 'Variance', (stats['variance'] as double? ?? 0).toStringAsFixed(2)], true),
        _pdfTableRow(['Minimum', '${stats['min'] ?? 0}', 'Maximum', '${stats['max'] ?? 0}'], false),
        _pdfTableRow(['Range', '${stats['range'] ?? 0}', 'Mode', '${stats['mode'] ?? 0}'], true),
      ],
    );
  }

  pw.Widget _pdfPeakHoursTable(List<Map<String, dynamic>> peaks) {
    final rows = peaks.take(8).toList();
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.blueGrey100),
      children: [
        _pdfTableHeaderRow(['Rank', 'Hour', 'Avg Occupancy', 'Max Occupancy', 'Data Points']),
        ...rows.asMap().entries.map((e) {
          final p = e.value;
          return _pdfTableRow([
            '#${e.key + 1}',
            '${p['hour']}:00 – ${(p['hour'] as int) + 1}:00',
            (p['average_occupancy'] as double).toStringAsFixed(1),
            '${p['max_occupancy']}',
            '${p['data_points']}',
          ], e.key.isOdd);
        }),
      ],
    );
  }

  pw.Widget _pdfAnomaliesTable(List<Map<String, dynamic>> anomalies, DateFormat fmt) {
    final rows = anomalies.take(10).toList();
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.blueGrey100),
      children: [
        _pdfTableHeaderRow(['Time', 'Type', 'Count', 'Z-Score', 'Deviation']),
        ...rows.asMap().entries.map((e) {
          final a  = e.value;
          final ts = DateTime.fromMillisecondsSinceEpoch(a['timestamp'] as int);
          return _pdfTableRow([
            fmt.format(ts),
            (a['type'] as String).toUpperCase(),
            '${a['count']}',
            (a['z_score'] as double).toStringAsFixed(2),
            (a['deviation'] as double).toStringAsFixed(1),
          ], e.key.isOdd);
        }),
      ],
    );
  }

  pw.Widget _pdfAlertSummary(List<Map<String, dynamic>> alerts, DateFormat fmt) {
    if (alerts.isEmpty) {
      return pw.Text('No alerts recorded.', style: const pw.TextStyle(color: PdfColors.grey600));
    }
    final recent = alerts.take(10).toList();
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.blueGrey100),
      children: [
        _pdfTableHeaderRow(['Timestamp', 'Level', 'Message', 'Acknowledged']),
        ...recent.asMap().entries.map((e) {
          final a  = e.value;
          final ts = DateTime.fromMillisecondsSinceEpoch(a['timestamp'] as int);
          return _pdfTableRow([
            fmt.format(ts),
            (a['level'] as String? ?? '').toUpperCase(),
            a['message'] as String? ?? '',
            (a['acknowledged'] as int? ?? 0) == 1 ? 'Yes' : 'No',
          ], e.key.isOdd);
        }),
      ],
    );
  }

  pw.Widget _pdfOccupancyTable(List<Map<String, dynamic>> data, DateFormat fmt) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.blueGrey100),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(1),
        2: const pw.FlexColumnWidth(1),
        3: const pw.FlexColumnWidth(1),
        4: const pw.FlexColumnWidth(1),
        5: const pw.FlexColumnWidth(1.5),
      },
      children: [
        _pdfTableHeaderRow(['Timestamp', 'Count', 'Capacity', 'Occ %', 'Status', 'Device']),
        ...data.asMap().entries.map((e) {
          final r   = e.value;
          final ts  = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int);
          final cnt = r['current_count'] as int;
          final cap = (r['max_capacity'] as int?) ?? 1;
          return _pdfTableRow([
            fmt.format(ts),
            '$cnt',
            '$cap',
            '${(cnt / cap * 100).toStringAsFixed(0)}%',
            r['status'] as String? ?? '',
            r['device_name'] as String? ?? '',
          ], e.key.isOdd);
        }),
      ],
    );
  }

  pw.TableRow _pdfTableHeaderRow(List<String> headers) {
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.blue800),
      children: headers.map((h) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          h,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      )).toList(),
    );
  }

  pw.TableRow _pdfTableRow(List<String> cells, bool shaded) {
    return pw.TableRow(
      decoration: shaded ? const pw.BoxDecoration(color: PdfColors.blueGrey50) : null,
      children: cells.map((c) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: pw.Text(c, style: const pw.TextStyle(fontSize: 9)),
      )).toList(),
    );
  }

  // ── Utility ───────────────────────────────────────────────────────────────

  String _reportTypeName(ReportType type) {
    switch (type) {
      case ReportType.daily:   return 'Daily';
      case ReportType.weekly:  return 'Weekly';
      case ReportType.monthly: return 'Monthly';
      case ReportType.custom:  return 'Custom';
    }
  }
}
