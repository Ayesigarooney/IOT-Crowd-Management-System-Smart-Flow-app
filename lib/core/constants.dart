class AppConstants {
  static const String appName = "SmartFlow";
  static const String tagline = "Intelligent Monitoring. Predictive Analytics.";
  static const String version = "2.0.0";

  static const int defaultMaxCapacity = 200;
  static const Duration reconnectDelay = Duration(seconds: 3);
  
  // Analytics constants
  static const int maxHistoricalDataPoints = 1000;
  static const int predictionWindowMinutes = 30;
  static const int alertHistoryLimit = 100;
  
  // Thresholds
  static const double highOccupancyThreshold = 0.8;
  static const double criticalOccupancyThreshold = 0.95;
  static const double lowFlowRateThreshold = 5.0;
  static const double highFlowRateThreshold = 50.0;

  // Default for initial AP mode (will be updated automatically)
  static String esp32Ip = "192.168.4.1";   // This will be auto-updated
  
  // Database
  static const String dbName = "smartflow.db";
  static const int dbVersion = 1;
}