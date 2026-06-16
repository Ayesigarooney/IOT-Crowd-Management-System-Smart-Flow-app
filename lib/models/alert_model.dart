class AlertModel {
  final int? id;
  final DateTime timestamp;
  final AlertLevel level;
  final String message;
  final bool acknowledged;

  AlertModel({
    this.id,
    required this.timestamp,
    required this.level,
    required this.message,
    this.acknowledged = false,
  });

  factory AlertModel.fromMap(Map<String, dynamic> map) {
    return AlertModel(
      id: map['id'] as int?,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      level: AlertLevel.fromString(map['level'] as String),
      message: map['message'] as String,
      acknowledged: (map['acknowledged'] as int) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'level': level.name,
      'message': message,
      'acknowledged': acknowledged ? 1 : 0,
    };
  }

  AlertModel copyWith({
    int? id,
    DateTime? timestamp,
    AlertLevel? level,
    String? message,
    bool? acknowledged,
  }) {
    return AlertModel(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      level: level ?? this.level,
      message: message ?? this.message,
      acknowledged: acknowledged ?? this.acknowledged,
    );
  }
}

enum AlertLevel {
  info,
  warning,
  critical;

  static AlertLevel fromString(String value) {
    return AlertLevel.values.firstWhere(
      (e) => e.name == value.toLowerCase(),
      orElse: () => AlertLevel.info,
    );
  }

  String get displayName {
    switch (this) {
      case AlertLevel.info:
        return 'Info';
      case AlertLevel.warning:
        return 'Warning';
      case AlertLevel.critical:
        return 'Critical';
    }
  }

  String get emoji {
    switch (this) {
      case AlertLevel.info:
        return 'ℹ️';
      case AlertLevel.warning:
        return '⚠️';
      case AlertLevel.critical:
        return '🚨';
    }
  }
}
