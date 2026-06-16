import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/occupancy_provider.dart';
import '../core/theme.dart';
import '../services/report_service.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int _selectedPeriod = 0;

  static const _bgColor = Color(0xFF0A0F1E);

  @override
  Widget build(BuildContext context) {
    final occupancyAsync = ref.watch(occupancyProvider);

    return Scaffold(
      backgroundColor: _bgColor,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            _buildPeriodToggle(),
            const SizedBox(height: 24),
            _buildSectionLabel('Summary'),
            const SizedBox(height: 12),
            occupancyAsync.when(
              data: (data) {
                final ppm    = data.flowRatePpm.clamp(0, 9999);
                final hourly = (ppm * 60).round();
                final daily  = hourly * 12;
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _MetricCard(label: 'This hour', value: '$hourly', unit: 'people', accentColor: const Color(0xFF3B8BD4))),
                        const SizedBox(width: 12),
                        Expanded(child: _MetricCard(label: 'Current flow', value: ppm.toStringAsFixed(1), unit: 'ppm', accentColor: const Color(0xFF1D9E75))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _MetricCard(label: 'Estimated day', value: '$daily', unit: 'people', accentColor: const Color(0xFFEF9F27))),
                        const SizedBox(width: 12),
                        const Expanded(child: _MetricCard(label: 'System status', value: 'LIVE', unit: 'active', accentColor: Color(0xFF7F77DD))),
                      ],
                    ),
                  ],
                );
              },
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
              error: (_, __) => const Text('No data available', style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 24),
            _buildPeakCard(),
            const SizedBox(height: 24),
            _buildChartSection(),
            const SizedBox(height: 32),
            // ── Report Generation Section ──────────────────────────────────
            const _ReportGenerationSection(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _bgColor,
      elevation: 0,
      title: Text('Analytics', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildPeriodToggle() {
    const periods = ['Today', 'Week', 'Month'];
    return Row(
      children: List.generate(periods.length, (i) {
        final active = _selectedPeriod == i;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _selectedPeriod = i),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: active ? Colors.blue : Colors.white12,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(periods[i], style: TextStyle(color: active ? Colors.white : Colors.grey)),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold));
  }

  Widget _buildPeakCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.withOpacity(0.2)),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning, color: Colors.red),
          SizedBox(width: 12),
          Text('Peak usage: 7PM – 8PM', style: TextStyle(color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildChartSection() {
    final data = [120, 180, 95, 210, 160, 130, 195];
    return Container(
      height: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(16)),
      child: BarChart(
        BarChartData(
          maxY: 250,
          barGroups: List.generate(data.length, (i) => BarChartGroupData(
            x: i,
            barRods: [BarChartRodData(toY: data[i].toDouble(), color: Colors.blue, width: 14)],
          )),
          titlesData: const FlTitlesData(show: false),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Report Generation Section widget
// ─────────────────────────────────────────────────────────────────────────────
class _ReportGenerationSection extends StatefulWidget {
  const _ReportGenerationSection();

  @override
  State<_ReportGenerationSection> createState() => _ReportGenerationSectionState();
}

class _ReportGenerationSectionState extends State<_ReportGenerationSection> {
  final _reportService = ReportService.instance;

  ReportType   _selectedType = ReportType.daily;
  ReportFormat _selectedFmt  = ReportFormat.pdf;
  bool         _isGenerating = false;
  ReportResult? _lastResult;
  DateTimeRange? _customRange;   // Flutter's DateTimeRange for the date picker
  List<FileSystemEntity> _savedReports = [];
  bool _showSaved = false;

  @override
  void initState() {
    super.initState();
    _loadSavedReports();
  }

  Future<void> _loadSavedReports() async {
    final reports = await _reportService.listSavedReports();
    if (mounted) setState(() => _savedReports = reports);
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(
            primary: AppTheme.primaryBlue,
            onPrimary: Colors.white,
            surface: const Color(0xFF1A2035),
          ),
        ),
        child: child!,
      ),
    );
    if (range != null) setState(() => _customRange = range);
  }

  Future<void> _generate() async {
    if (_selectedType == ReportType.custom && _customRange == null) {
      await _pickCustomRange();
      if (_customRange == null) return;
    }
    setState(() { _isGenerating = true; _lastResult = null; });

    final result = await _reportService.generateReport(
      type: _selectedType,
      format: _selectedFmt,
      customRange: _customRange == null
          ? null
          : ReportDateRange(start: _customRange!.start, end: _customRange!.end),
    );

    setState(() { _isGenerating = false; _lastResult = result; });

    if (result.success) {
      await _loadSavedReports();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Report saved: ${result.fileName}'),
          backgroundColor: AppTheme.successGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          action: SnackBarAction(
            label: 'Open',
            textColor: Colors.white,
            onPressed: () => _reportService.openReport(result),
          ),
        ));
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result.errorMessage ?? 'Report generation failed'),
          backgroundColor: AppTheme.errorRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Section header ─────────────────────────────────────────────────
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppTheme.primaryBlue, AppTheme.secondaryTeal]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.summarize_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Report Generation',
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                Text('Generate & save stakeholder reports',
                    style: GoogleFonts.inter(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // ── Report type ────────────────────────────────────────────────────
        _buildCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardLabel('REPORT PERIOD'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: ReportType.values.map((t) {
                final sel = _selectedType == t;
                return ChoiceChip(
                  label: Text(_typeName(t)),
                  selected: sel,
                  onSelected: (_) => setState(() => _selectedType = t),
                  selectedColor: AppTheme.primaryBlue,
                  labelStyle: GoogleFonts.inter(
                    color: sel ? Colors.white : Colors.white70,
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                  ),
                  backgroundColor: Colors.white10,
                  side: BorderSide(color: sel ? AppTheme.primaryBlue : Colors.white24),
                );
              }).toList(),
            ),
            if (_selectedType == ReportType.custom) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _pickCustomRange,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.primaryBlue.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.date_range, color: AppTheme.primaryBlue, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        _customRange == null
                            ? 'Tap to select date range'
                            : '${DateFormat('MMM d').format(_customRange!.start)} – ${DateFormat('MMM d, y').format(_customRange!.end)}',
                        style: GoogleFonts.inter(color: AppTheme.primaryBlue, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        )),
        const SizedBox(height: 12),

        // ── Format ────────────────────────────────────────────────────────
        _buildCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardLabel('OUTPUT FORMAT'),
            const SizedBox(height: 10),
            Row(children: [
              _formatOption(ReportFormat.pdf, Icons.picture_as_pdf_rounded, 'PDF Report',
                  'Professional document\nwith full analysis'),
              const SizedBox(width: 10),
              _formatOption(ReportFormat.csv, Icons.table_chart_rounded, 'CSV Spreadsheet',
                  'Raw data for\nfurther analysis'),
            ]),
          ],
        )),
        const SizedBox(height: 12),

        // ── Contents info ─────────────────────────────────────────────────
        _buildCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardLabel('REPORT CONTENTS'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8, runSpacing: 6,
              children: [
                _infoChip(Icons.analytics_outlined,       'Occupancy Statistics'),
                _infoChip(Icons.trending_up,              'Peak Hour Analysis'),
                _infoChip(Icons.warning_amber_outlined,   'Anomaly Detection'),
                _infoChip(Icons.notifications_outlined,   'Alert Summary'),
                _infoChip(Icons.table_rows_outlined,      'Full Data Log'),
                _infoChip(Icons.calculate_outlined,       'Statistical Summary'),
              ],
            ),
          ],
        )),
        const SizedBox(height: 16),

        // ── Generate button ────────────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _isGenerating ? null : _generate,
            icon: _isGenerating
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.download_rounded),
            label: Text(
              _isGenerating ? 'Generating Report…' : 'Generate & Save Report',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
          ),
        ),

        // ── Last result ────────────────────────────────────────────────────
        if (_lastResult != null && _lastResult!.success) ...[
          const SizedBox(height: 12),
          _buildResultCard(_lastResult!),
        ],

        const SizedBox(height: 24),

        // ── Saved reports ──────────────────────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Saved Reports (${_savedReports.length})',
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
            TextButton.icon(
              onPressed: () => setState(() => _showSaved = !_showSaved),
              icon: Icon(_showSaved ? Icons.expand_less : Icons.expand_more, color: AppTheme.primaryBlue),
              label: Text(_showSaved ? 'Hide' : 'Show',
                  style: GoogleFonts.inter(color: AppTheme.primaryBlue, fontWeight: FontWeight.w600)),
            ),
          ],
        ),

        if (_showSaved) ...[
          const SizedBox(height: 8),
          _savedReports.isEmpty
              ? _buildCard(child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(children: [
                      const Icon(Icons.folder_open_rounded, size: 40, color: Colors.white24),
                      const SizedBox(height: 8),
                      Text('No reports saved yet',
                          style: GoogleFonts.inter(color: Colors.white38, fontSize: 14)),
                    ]),
                  ),
                ))
              : _buildCard(child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _savedReports.length,
                  separatorBuilder: (_, __) => const Divider(color: Colors.white12, height: 1),
                  itemBuilder: (_, i) => _savedReportTile(_savedReports[i]),
                )),
        ],
      ],
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Widget _buildCard({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.06),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white12),
    ),
    child: child,
  );

  Widget _cardLabel(String text) => Text(text,
    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600,
        color: Colors.white38, letterSpacing: 0.8));

  Widget _formatOption(ReportFormat fmt, IconData icon, String title, String subtitle) {
    final sel = _selectedFmt == fmt;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFmt = fmt),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: sel ? AppTheme.primaryBlue.withOpacity(0.2) : Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? AppTheme.primaryBlue : Colors.white12, width: sel ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: sel ? AppTheme.primaryBlue : Colors.white38, size: 28),
              const SizedBox(height: 8),
              Text(title, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700,
                  color: sel ? Colors.white : Colors.white70)),
              const SizedBox(height: 4),
              Text(subtitle, style: GoogleFonts.inter(fontSize: 11, color: Colors.white38)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppTheme.secondaryTeal.withOpacity(0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.secondaryTeal.withOpacity(0.3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppTheme.secondaryTeal),
        const SizedBox(width: 5),
        Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.secondaryTeal, fontWeight: FontWeight.w500)),
      ],
    ),
  );

  Widget _buildResultCard(ReportResult result) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppTheme.successGreen.withOpacity(0.1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppTheme.successGreen.withOpacity(0.3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(Icons.check_circle_rounded, color: AppTheme.successGreen, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(result.fileName ?? '',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
              overflow: TextOverflow.ellipsis),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${result.recordCount} records • ${result.format == ReportFormat.pdf ? 'PDF' : 'CSV'}',
            style: GoogleFonts.inter(fontSize: 12, color: Colors.white54)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _reportService.openReport(result),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text('Open', style: GoogleFonts.inter(fontSize: 13)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.successGreen,
              side: BorderSide(color: AppTheme.successGreen.withOpacity(0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
          )),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _reportService.shareReport(result),
            icon: const Icon(Icons.share_rounded, size: 16),
            label: Text('Share', style: GoogleFonts.inter(fontSize: 13)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.primaryBlue,
              side: BorderSide(color: AppTheme.primaryBlue.withOpacity(0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
          )),
        ]),
      ],
    ),
  );

  Widget _savedReportTile(FileSystemEntity entity) {
    final name   = entity.path.split('/').last.split('\\').last;
    final stat   = entity.statSync();
    final isPdf  = name.endsWith('.pdf');
    final modified = DateFormat('MMM d, y HH:mm').format(stat.modified);
    final sizeKb = (stat.size / 1024).toStringAsFixed(1);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (isPdf ? Colors.red : Colors.green).withOpacity(0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          isPdf ? Icons.picture_as_pdf_rounded : Icons.table_chart_rounded,
          color: isPdf ? Colors.redAccent : Colors.greenAccent,
          size: 22,
        ),
      ),
      title: Text(name,
          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
          overflow: TextOverflow.ellipsis),
      subtitle: Text('$modified • ${sizeKb}KB',
          style: GoogleFonts.inter(fontSize: 11, color: Colors.white38)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.open_in_new, size: 18, color: Colors.white54),
            tooltip: 'Open',
            onPressed: () => ReportService.instance.openReport(ReportResult(
              success: true, filePath: entity.path, fileName: name,
              format: isPdf ? ReportFormat.pdf : ReportFormat.csv,
            )),
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded, size: 18, color: Colors.white54),
            tooltip: 'Share',
            onPressed: () => ReportService.instance.shareReport(ReportResult(
              success: true, filePath: entity.path, fileName: name,
              format: isPdf ? ReportFormat.pdf : ReportFormat.csv,
            )),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
            tooltip: 'Delete',
            onPressed: () async {
              await _reportService.deleteReport(entity.path);
              await _loadSavedReports();
            },
          ),
        ],
      ),
    );
  }

  String _typeName(ReportType t) {
    switch (t) {
      case ReportType.daily:   return 'Daily';
      case ReportType.weekly:  return 'Weekly';
      case ReportType.monthly: return 'Monthly';
      case ReportType.custom:  return 'Custom Range';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Metric card (unchanged)
// ─────────────────────────────────────────────────────────────────────────────
class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.accentColor,
  });

  final String label;
  final String value;
  final String unit;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
          Text(unit, style: const TextStyle(color: Colors.white38)),
        ],
      ),
    );
  }
}