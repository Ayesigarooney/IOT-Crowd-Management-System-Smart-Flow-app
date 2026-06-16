import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/occupancy_data.dart';
import '../core/constants.dart';

/// Advanced database service for storing historical occupancy data
class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  final _alertsController = StreamController<void>.broadcast();
  Stream<void> get alertsStream => _alertsController.stream;

  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(AppConstants.dbName);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // Historical occupancy data
    await db.execute('''
      CREATE TABLE occupancy_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp INTEGER NOT NULL,
        current_count INTEGER NOT NULL,
        max_capacity INTEGER NOT NULL,
        flow_rate_ppm REAL NOT NULL,
        status TEXT NOT NULL,
        gate_mode TEXT NOT NULL,
        device_name TEXT NOT NULL,
        wifi_rssi INTEGER
      )
    ''');

    // Alerts history
    await db.execute('''
      CREATE TABLE alerts_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp INTEGER NOT NULL,
        level TEXT NOT NULL,
        message TEXT NOT NULL,
        acknowledged INTEGER DEFAULT 0
      )
    ''');

    // Analytics cache
    await db.execute('''
      CREATE TABLE analytics_cache (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL UNIQUE,
        peak_occupancy INTEGER NOT NULL,
        average_occupancy REAL NOT NULL,
        total_entries INTEGER NOT NULL,
        total_exits INTEGER NOT NULL,
        busiest_hour INTEGER NOT NULL
      )
    ''');

    // Create indexes for better query performance
    await db.execute('CREATE INDEX idx_timestamp ON occupancy_history(timestamp)');
    await db.execute('CREATE INDEX idx_alert_timestamp ON alerts_history(timestamp)');
  }

  // ═══════════════════════════════════════════════════════════════
  // OCCUPANCY HISTORY
  // ═══════════════════════════════════════════════════════════════

  Future<int> insertOccupancyData(OccupancyData data) async {
    final db = await database;
    
    // Keep only last N records to prevent database bloat
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM occupancy_history')
    ) ?? 0;
    
    if (count >= AppConstants.maxHistoricalDataPoints) {
      await db.rawDelete(
        'DELETE FROM occupancy_history WHERE id IN '
        '(SELECT id FROM occupancy_history ORDER BY timestamp ASC LIMIT ?)',
        [count - AppConstants.maxHistoricalDataPoints + 1]
      );
    }

    return await db.insert('occupancy_history', {
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'current_count': data.currentCount,
      'max_capacity': data.maxCapacity,
      'flow_rate_ppm': data.flowRatePpm,
      'status': data.status,
      'gate_mode': data.gateMode,
      'device_name': data.deviceName,
      'wifi_rssi': data.wifiRssi,
    });
  }

  Future<List<Map<String, dynamic>>> getOccupancyHistory({
    int? limit,
    DateTime? startTime,
    DateTime? endTime,
  }) async {
    final db = await database;
    
    String query = 'SELECT * FROM occupancy_history';
    List<dynamic> args = [];
    
    if (startTime != null || endTime != null) {
      query += ' WHERE';
      if (startTime != null) {
        query += ' timestamp >= ?';
        args.add(startTime.millisecondsSinceEpoch);
      }
      if (endTime != null) {
        if (startTime != null) query += ' AND';
        query += ' timestamp <= ?';
        args.add(endTime.millisecondsSinceEpoch);
      }
    }
    
    query += ' ORDER BY timestamp DESC';
    
    if (limit != null) {
      query += ' LIMIT ?';
      args.add(limit);
    }

    return await db.rawQuery(query, args);
  }

  Future<Map<String, dynamic>?> getLatestOccupancy() async {
    final db = await database;
    final results = await db.query(
      'occupancy_history',
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    return results.isNotEmpty ? results.first : null;
  }

  // ═══════════════════════════════════════════════════════════════
  // ALERTS HISTORY
  // ═══════════════════════════════════════════════════════════════

  Future<int> insertAlert(String level, String message) async {
    final db = await database;
    final id = await db.insert('alerts_history', {
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'level': level,
      'message': message,
      'acknowledged': 0,
    });
    _alertsController.add(null);
    return id;
  }

  Future<List<Map<String, dynamic>>> getAlerts({
    int? limit,
    bool? acknowledgedOnly,
  }) async {
    final db = await database;
    
    String query = 'SELECT * FROM alerts_history';
    List<dynamic> args = [];
    
    if (acknowledgedOnly != null) {
      query += ' WHERE acknowledged = ?';
      args.add(acknowledgedOnly ? 1 : 0);
    }
    
    query += ' ORDER BY timestamp DESC';
    
    if (limit != null) {
      query += ' LIMIT ?';
      args.add(limit);
    }

    return await db.rawQuery(query, args);
  }

  Future<int> acknowledgeAlert(int id) async {
    final db = await database;
    final result = await db.update(
      'alerts_history',
      {'acknowledged': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
    _alertsController.add(null);
    return result;
  }

  Future<int> clearOldAlerts(Duration age) async {
    final db = await database;
    final cutoff = DateTime.now().subtract(age).millisecondsSinceEpoch;
    final result = await db.delete(
      'alerts_history',
      where: 'timestamp < ?',
      whereArgs: [cutoff],
    );
    _alertsController.add(null);
    return result;
  }

  Future<int> deleteAlert(int id) async {
    final db = await database;
    final result = await db.delete(
      'alerts_history',
      where: 'id = ?',
      whereArgs: [id],
    );
    _alertsController.add(null);
    return result;
  }

  // ═══════════════════════════════════════════════════════════════
  // ANALYTICS
  // ═══════════════════════════════════════════════════════════════

  Future<Map<String, dynamic>> getDailyAnalytics(DateTime date) async {
    final db = await database;
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    final results = await db.rawQuery('''
      SELECT 
        MAX(current_count) as peak_occupancy,
        AVG(current_count) as average_occupancy,
        COUNT(*) as data_points
      FROM occupancy_history
      WHERE timestamp >= ? AND timestamp < ?
    ''', [startOfDay.millisecondsSinceEpoch, endOfDay.millisecondsSinceEpoch]);

    return results.first;
  }

  Future<List<Map<String, dynamic>>> getHourlyDistribution(DateTime date) async {
    final db = await database;
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return await db.rawQuery('''
      SELECT 
        CAST((timestamp / 3600000) % 24 AS INTEGER) as hour,
        AVG(current_count) as avg_count,
        MAX(current_count) as max_count
      FROM occupancy_history
      WHERE timestamp >= ? AND timestamp < ?
      GROUP BY hour
      ORDER BY hour
    ''', [startOfDay.millisecondsSinceEpoch, endOfDay.millisecondsSinceEpoch]);
  }

  // ═══════════════════════════════════════════════════════════════
  // MAINTENANCE
  // ═══════════════════════════════════════════════════════════════

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('occupancy_history');
    await db.delete('alerts_history');
    await db.delete('analytics_cache');
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}
