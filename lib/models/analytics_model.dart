class AnalyticsModel {
  final DateTime date;
  final int peakOccupancy;
  final double averageOccupancy;
  final int totalEntries;
  final int totalExits;
  final int busiestHour;
  final Map<String, dynamic>? statistics;
  final List<HourlyData>? hourlyDistribution;

  AnalyticsModel({
    required this.date,
    required this.peakOccupancy,
    required this.averageOccupancy,
    required this.totalEntries,
    required this.totalExits,
    required this.busiestHour,
    this.statistics,
    this.hourlyDistribution,
  });

  factory AnalyticsModel.fromMap(Map<String, dynamic> map) {
    return AnalyticsModel(
      date: DateTime.parse(map['date'] as String),
      peakOccupancy: map['peak_occupancy'] as int,
      averageOccupancy: (map['average_occupancy'] as num).toDouble(),
      totalEntries: map['total_entries'] as int,
      totalExits: map['total_exits'] as int,
      busiestHour: map['busiest_hour'] as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'date': date.toIso8601String().split('T')[0],
      'peak_occupancy': peakOccupancy,
      'average_occupancy': averageOccupancy,
      'total_entries': totalEntries,
      'total_exits': totalExits,
      'busiest_hour': busiestHour,
    };
  }
}

class HourlyData {
  final int hour;
  final double averageCount;
  final int maxCount;

  HourlyData({
    required this.hour,
    required this.averageCount,
    required this.maxCount,
  });

  factory HourlyData.fromMap(Map<String, dynamic> map) {
    return HourlyData(
      hour: map['hour'] as int,
      averageCount: (map['avg_count'] as num).toDouble(),
      maxCount: map['max_count'] as int,
    );
  }

  String get hourLabel {
    final period = hour < 12 ? 'AM' : 'PM';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$displayHour $period';
  }
}

class PredictionModel {
  final int predictedCount;
  final double confidence;
  final String trend;
  final double slope;
  final int minutesToFull;
  final double rSquared;

  PredictionModel({
    required this.predictedCount,
    required this.confidence,
    required this.trend,
    required this.slope,
    required this.minutesToFull,
    required this.rSquared,
  });

  factory PredictionModel.fromMap(Map<String, dynamic> map) {
    return PredictionModel(
      predictedCount: map['predicted_count'] as int,
      confidence: (map['confidence'] as num).toDouble(),
      trend: map['trend'] as String,
      slope: (map['slope'] as num).toDouble(),
      minutesToFull: map['minutes_to_full'] as int,
      rSquared: (map['r_squared'] as num).toDouble(),
    );
  }

  String get trendDisplay {
    switch (trend) {
      case 'rapidly_increasing':
        return '📈 Rapidly Increasing';
      case 'increasing':
        return '↗️ Increasing';
      case 'stable':
        return '➡️ Stable';
      case 'decreasing':
        return '↘️ Decreasing';
      case 'rapidly_decreasing':
        return '📉 Rapidly Decreasing';
      default:
        return '❓ Unknown';
    }
  }

  String get confidenceLevel {
    if (confidence >= 0.8) return 'High';
    if (confidence >= 0.5) return 'Medium';
    return 'Low';
  }
}
