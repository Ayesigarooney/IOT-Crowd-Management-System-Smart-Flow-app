import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../services/database_service.dart';
import '../services/analytics_service.dart';
import '../core/theme.dart';
import '../widgets/stat_card.dart';
import '../models/analytics_model.dart';

class AdvancedAnalyticsScreen extends ConsumerStatefulWidget {
  const AdvancedAnalyticsScreen({super.key});

  @override
  ConsumerState<AdvancedAnalyticsScreen> createState() => _AdvancedAnalyticsScreenState();
}

class _AdvancedAnalyticsScreenState extends ConsumerState<AdvancedAnalyticsScreen> {
  final _analyticsService = AnalyticsService();
  final _dbService = DatabaseService.instance;
  
  DateTime _selectedDate = DateTime.now();
  Map<String, dynamic>? _statistics;
  List<HourlyData>? _hourlyData;
  List<Map<String, dynamic>>? _peakHours;
  List<Map<String, dynamic>>? _anomalies;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    setState(() => _isLoading = true);

    try {
      final stats = await _analyticsService.getStatistics(
        startTime: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day),
        endTime: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 23, 59, 59),
      );

      final hourlyDist = await _dbService.getHourlyDistribution(_selectedDate);
      final peaks = await _analyticsService.getPeakHours();
      final anomalies = await _analyticsService.detectAnomalies();

      setState(() {
        _statistics = stats;
        _hourlyData = hourlyDist.map((e) => HourlyData.fromMap(e)).toList();
        _peakHours = peaks;
        _anomalies = anomalies;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading analytics: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('Advanced Analytics', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: _selectDate,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnalytics,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAnalytics,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Date selector
                    _buildDateSelector(),
                    const SizedBox(height: 20),

                    // Statistics cards
                    if (_statistics != null) _buildStatisticsCards(),
                    const SizedBox(height: 20),

                    // Hourly distribution chart
                    if (_hourlyData != null && _hourlyData!.isNotEmpty) ...[
                      _buildSectionHeader('Hourly Distribution'),
                      const SizedBox(height: 12),
                      _buildHourlyChart(),
                      const SizedBox(height: 24),
                    ],

                    // Peak hours
                    if (_peakHours != null && _peakHours!.isNotEmpty) ...[
                      _buildSectionHeader('Peak Hours'),
                      const SizedBox(height: 12),
                      _buildPeakHoursList(),
                      const SizedBox(height: 24),
                    ],

                    // Anomalies
                    if (_anomalies != null && _anomalies!.isNotEmpty) ...[
                      _buildSectionHeader('Detected Anomalies'),
                      const SizedBox(height: 12),
                      _buildAnomaliesList(),
                    ],

                    if (_statistics?['count'] == 0) ...[
                      const SizedBox(height: 40),
                      Center(
                        child: Column(
                          children: [
                            Icon(Icons.analytics_outlined, size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 16),
                            Text(
                              'No data available for selected date',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildDateSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.calendar_month, color: AppTheme.primaryBlue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Selected Date',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('EEEE, MMMM d, y').format(_selectedDate),
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_calendar),
              onPressed: _selectDate,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatisticsCards() {
    final stats = _statistics!;
    
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Mean Occupancy',
                value: stats['mean'].toStringAsFixed(1),
                icon: Icons.analytics,
                color: AppTheme.primaryBlue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Median',
                value: stats['median'].toStringAsFixed(1),
                icon: Icons.show_chart,
                color: AppTheme.secondaryTeal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Std Deviation',
                value: stats['std_dev'].toStringAsFixed(2),
                icon: Icons.trending_up,
                color: AppTheme.accentPurple,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Range',
                value: '${stats['min']}-${stats['max']}',
                icon: Icons.straighten,
                color: AppTheme.warningOrange,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHourlyChart() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Occupancy by Hour',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 250,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: _hourlyData!.map((e) => e.maxCount).reduce((a, b) => a > b ? a : b).toDouble() * 1.2,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final hour = _hourlyData![groupIndex].hour;
                        return BarTooltipItem(
                          '${hour}:00\n${rod.toY.toInt()} people',
                          GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          if (value.toInt() >= _hourlyData!.length) return const SizedBox();
                          final hour = _hourlyData![value.toInt()].hour;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '$hour',
                              style: GoogleFonts.inter(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: GoogleFonts.inter(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 20,
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: _hourlyData!.asMap().entries.map((entry) {
                    return BarChartGroupData(
                      x: entry.key,
                      barRods: [
                        BarChartRodData(
                          toY: entry.value.averageCount,
                          color: AppTheme.primaryBlue,
                          width: 16,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeakHoursList() {
    return Card(
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _peakHours!.take(5).length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final peak = _peakHours![index];
          final hour = peak['hour'] as int;
          final avg = peak['average_occupancy'] as double;
          final max = peak['max_occupancy'] as int;

          return ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  '${index + 1}',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
            ),
            title: Text(
              '${hour}:00 - ${hour + 1}:00',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Avg: ${avg.toStringAsFixed(1)} | Max: $max',
              style: GoogleFonts.inter(fontSize: 12),
            ),
            trailing: Icon(Icons.trending_up, color: AppTheme.warningOrange),
          );
        },
      ),
    );
  }

  Widget _buildAnomaliesList() {
    return Card(
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _anomalies!.take(10).length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final anomaly = _anomalies![index];
          final timestamp = DateTime.fromMillisecondsSinceEpoch(anomaly['timestamp'] as int);
          final type = anomaly['type'] as String;
          final count = anomaly['count'] as int;
          final zScore = anomaly['z_score'] as double;

          return ListTile(
            leading: Icon(
              type == 'spike' ? Icons.arrow_upward : Icons.arrow_downward,
              color: type == 'spike' ? AppTheme.errorRed : AppTheme.successGreen,
            ),
            title: Text(
              DateFormat('HH:mm:ss').format(timestamp),
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Count: $count | Z-Score: ${zScore.toStringAsFixed(2)}',
              style: GoogleFonts.inter(fontSize: 12),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (type == 'spike' ? AppTheme.errorRed : AppTheme.successGreen).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                type.toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: type == 'spike' ? AppTheme.errorRed : AppTheme.successGreen,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );

    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _loadAnalytics();
    }
  }
}
