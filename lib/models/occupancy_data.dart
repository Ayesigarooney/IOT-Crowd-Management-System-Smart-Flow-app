class OccupancyData {
  final int currentCount;
  final int maxCapacity;
  final double flowRatePpm;
  final String status;
  final bool isFull;
  final String gateMode;
  final List<String> gateLog;
  final String deviceName;
  final int estimatedMinutesToFull;
  final String recommendation;

  // ✅ NEW FIELD
  final int? wifiRssi;

  OccupancyData({
    required this.currentCount,
    required this.maxCapacity,
    this.flowRatePpm = 0.0,
    String? status,
    bool? isFull,
    this.gateMode = "AUTO",
    this.gateLog = const [],
    this.deviceName = "Main Entrance",
    this.estimatedMinutesToFull = 0,
    this.recommendation = "",
    this.wifiRssi, // ✅ added
  })  : isFull = (currentCount >= maxCapacity),
        status = status ??
            (currentCount >= maxCapacity
                ? "FULL"
                : currentCount >= (maxCapacity * 0.8)
                    ? "WARNING"
                    : "SAFE");

  /// =========================
  /// COPY WITH (UPDATED)
  /// =========================
  OccupancyData copyWith({
    int? currentCount,
    int? maxCapacity,
    double? flowRatePpm,
    String? status,
    String? gateMode,
    List<String>? gateLog,
    String? deviceName,
    int? estimatedMinutesToFull,
    String? recommendation,
    int? wifiRssi, // ✅ added
  }) {
    final newCount = currentCount ?? this.currentCount;
    final newMax = maxCapacity ?? this.maxCapacity;

    return OccupancyData(
      currentCount: newCount,
      maxCapacity: newMax,
      flowRatePpm: flowRatePpm ?? this.flowRatePpm,
      status: status ??
          (newCount >= newMax
              ? "FULL"
              : newCount >= (newMax * 0.8)
                  ? "WARNING"
                  : "SAFE"),
      gateMode: gateMode ?? this.gateMode,
      gateLog: List<String>.from(gateLog ?? this.gateLog),
      deviceName: deviceName ?? this.deviceName,
      estimatedMinutesToFull:
          estimatedMinutesToFull ?? this.estimatedMinutesToFull,
      recommendation: recommendation ?? this.recommendation,
      wifiRssi: wifiRssi ?? this.wifiRssi, // ✅ added
    );
  }

  /// =========================
  /// FROM JSON (UPDATED)
  /// =========================
  factory OccupancyData.fromJson(Map<String, dynamic> json) {
    final current = (json['current_count'] ?? 0) as int;
    final maxCap = (json['max_capacity'] ?? 1) as int;

    return OccupancyData(
      currentCount: current,
      maxCapacity: maxCap,
      flowRatePpm: (json['flow_rate_ppm'] ?? 0).toDouble(),
      status: json['status'] ?? "SAFE",
      gateMode: json['gate_mode'] ?? "AUTO",
      deviceName: json['device_name'] ?? "Main Entrance",
      estimatedMinutesToFull:
          json['estimated_minutes_to_full'] ?? 0,
      recommendation: json['recommendation'] ?? "",
      gateLog: (json['gate_log'] is List)
          ? List<String>.from(json['gate_log'])
          : const [],
      wifiRssi: json['wifi_rssi'], // ✅ added
    );
  }

  /// =========================
  /// TO JSON (OPTIONAL UPDATE)
  /// =========================
  Map<String, dynamic> toJson() {
    return {
      "current_count": currentCount,
      "max_capacity": maxCapacity,
      "flow_rate_ppm": flowRatePpm,
      "status": status,
      "gate_mode": gateMode,
      "device_name": deviceName,
      "estimated_minutes_to_full": estimatedMinutesToFull,
      "gate_log": gateLog,
      "wifi_rssi": wifiRssi, // ✅ added
    };
  }
}