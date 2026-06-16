import 'dart:math';
import '../models/occupancy_data.dart';
import 'database_service.dart';

/// Advanced analytics service with predictive capabilities
class AnalyticsService {
  final DatabaseService _db = DatabaseService.instance;

  // ═══════════════════════════════════════════════════════════════
  // PREDICTIVE ANALYTICS
  // ═══════════════════════════════════════════════════════════════

  /// Predicts future occupancy using linear regression on recent data
  Future<Map<String, dynamic>> predictOccupancy({
    required int currentCount,
    required int maxCapacity,
    int minutesAhead = 30,
  }) async {
    final recentData = await _db.getOccupancyHistory(limit: 50);
    
    if (recentData.length < 10) {
      return {
        'predicted_count': currentCount,
        'confidence': 0.0,
        'trend': 'insufficient_data',
        'minutes_to_full': -1,
      };
    }

    // Simple linear regression
    final points = recentData.reversed.toList();
    final n = points.length;
    
    double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0;
    
    for (int i = 0; i < n; i++) {
      final x = i.toDouble();
      final y = (points[i]['current_count'] as int).toDouble();
      sumX += x;
      sumY += y;
      sumXY += x * y;
      sumX2 += x * x;
    }
    
    final slope = (n * sumXY - sumX * sumY) / (n * sumX2 - sumX * sumX);
    final intercept = (sumY - slope * sumX) / n;
    
    // Predict future value
    final futureX = n + (minutesAhead / 5); // Assuming 5-minute intervals
    final predictedCount = (slope * futureX + intercept).round().clamp(0, maxCapacity);
    
    // Calculate confidence based on R²
    final meanY = sumY / n;
    double ssTotal = 0, ssResidual = 0;
    
    for (int i = 0; i < n; i++) {
      final y = (points[i]['current_count'] as int).toDouble();
      final predicted = slope * i + intercept;
      ssTotal += pow(y - meanY, 2);
      ssResidual += pow(y - predicted, 2);
    }
    
    final rSquared = 1 - (ssResidual / ssTotal);
    final confidence = rSquared.clamp(0.0, 1.0);
    
    // Determine trend
    String trend;
    if (slope > 2) {
      trend = 'rapidly_increasing';
    } else if (slope > 0.5) {
      trend = 'increasing';
    } else if (slope < -2) {
      trend = 'rapidly_decreasing';
    } else if (slope < -0.5) {
      trend = 'decreasing';
    } else {
      trend = 'stable';
    }
    
    // Calculate minutes to full
    int minutesToFull = -1;
    if (slope > 0 && currentCount < maxCapacity) {
      final remaining = maxCapacity - currentCount;
      minutesToFull = ((remaining / slope) * 5).round(); // 5-minute intervals
    }
    
    return {
      'predicted_count': predictedCount,
      'confidence': confidence,
      'trend': trend,
      'slope': slope,
      'minutes_to_full': minutesToFull,
      'r_squared': rSquared,
    };
  }

  // ═══════════════════════════════════════════════════════════════
  // STATISTICAL ANALYSIS
  // ═══════════════════════════════════════════════════════════════

  Future<Map<String, dynamic>> getStatistics({
    DateTime? startTime,
    DateTime? endTime,
  }) async {
    final data = await _db.getOccupancyHistory(
      startTime: startTime,
      endTime: endTime,
    );

    if (data.isEmpty) {
      return {
        'mean': 0.0,
        'median': 0.0,
        'mode': 0,
        'std_dev': 0.0,
        'min': 0,
        'max': 0,
        'range': 0,
        'variance': 0.0,
      };
    }

    final counts = data.map((e) => e['current_count'] as int).toList();
    counts.sort();

    // Mean
    final mean = counts.reduce((a, b) => a + b) / counts.length;

    // Median
    final median = counts.length % 2 == 0
        ? (counts[counts.length ~/ 2 - 1] + counts[counts.length ~/ 2]) / 2
        : counts[counts.length ~/ 2].toDouble();

    // Mode
    final frequency = <int, int>{};
    for (final count in counts) {
      frequency[count] = (frequency[count] ?? 0) + 1;
    }
    final mode = frequency.entries.reduce((a, b) => a.value > b.value ? a : b).key;

    // Standard deviation and variance
    final variance = counts.map((x) => pow(x - mean, 2)).reduce((a, b) => a + b) / counts.length;
    final stdDev = sqrt(variance);

    return {
      'mean': mean,
      'median': median,
      'mode': mode,
      'std_dev': stdDev,
      'min': counts.first,
      'max': counts.last,
      'range': counts.last - counts.first,
      'variance': variance,
      'count': counts.length,
    };
  }

  // ═══════════════════════════════════════════════════════════════
  // PATTERN DETECTION
  // ═══════════════════════════════════════════════════════════════

  Future<List<Map<String, dynamic>>> detectAnomalies({
    double threshold = 2.0, // Standard deviations
  }) async {
    final data = await _db.getOccupancyHistory(limit: 200);
    
    if (data.length < 30) return [];

    final counts = data.map((e) => e['current_count'] as int).toList();
    final mean = counts.reduce((a, b) => a + b) / counts.length;
    final variance = counts.map((x) => pow(x - mean, 2)).reduce((a, b) => a + b) / counts.length;
    final stdDev = sqrt(variance);

    final anomalies = <Map<String, dynamic>>[];

    for (int i = 0; i < data.length; i++) {
      final count = counts[i];
      final zScore = (count - mean) / stdDev;

      if (zScore.abs() > threshold) {
        anomalies.add({
          'timestamp': data[i]['timestamp'],
          'count': count,
          'z_score': zScore,
          'deviation': count - mean,
          'type': zScore > 0 ? 'spike' : 'drop',
        });
      }
    }

    return anomalies;
  }

  /// Identifies peak hours based on historical data
  Future<List<Map<String, dynamic>>> getPeakHours() async {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    
    final data = await _db.getOccupancyHistory(
      startTime: weekAgo,
      endTime: now,
    );

    if (data.isEmpty) return [];

    // Group by hour
    final hourlyData = <int, List<int>>{};
    
    for (final record in data) {
      final timestamp = record['timestamp'] as int;
      final hour = DateTime.fromMillisecondsSinceEpoch(timestamp).hour;
      final count = record['current_count'] as int;
      
      hourlyData.putIfAbsent(hour, () => []).add(count);
    }

    // Calculate average for each hour
    final hourlyAverages = hourlyData.entries.map((entry) {
      final avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
      return {
        'hour': entry.key,
        'average_occupancy': avg,
        'max_occupancy': entry.value.reduce(max),
        'data_points': entry.value.length,
      };
    }).toList();

    hourlyAverages.sort((a, b) => 
      (b['average_occupancy'] as double).compareTo(a['average_occupancy'] as double)
    );

    return hourlyAverages;
  }

  // ═══════════════════════════════════════════════════════════════
  // RECOMMENDATIONS
  // ═══════════════════════════════════════════════════════════════

  Future<String> getRecommendation(OccupancyData data) async {
    final prediction = await predictOccupancy(
      currentCount: data.currentCount,
      maxCapacity: data.maxCapacity,
    );

    final occupancyRate = data.currentCount / data.maxCapacity;
    final trend = prediction['trend'] as String;

    if (occupancyRate >= 0.95) {
      return '🚨 Critical: Restrict entry immediately. Consider opening additional gates.';
    } else if (occupancyRate >= 0.8 && trend.contains('increasing')) {
      return '⚠️ High occupancy with upward trend. Prepare to restrict entry in ${prediction['minutes_to_full']} minutes.';
    } else if (trend == 'rapidly_increasing') {
      return '📈 Rapid increase detected. Monitor closely and prepare crowd control measures.';
    } else if (occupancyRate < 0.3 && trend.contains('decreasing')) {
      return '✅ Low occupancy. Good time for maintenance or cleaning activities.';
    } else if (trend == 'stable') {
      return '✓ Occupancy stable. Normal operations.';
    } else {
      return 'Monitor occupancy levels and adjust as needed.';
    }
  }
}
