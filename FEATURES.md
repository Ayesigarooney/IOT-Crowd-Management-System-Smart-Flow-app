# SmartFlow Features Documentation

## 📊 Core Features

### 1. Real-Time Monitoring

#### Live Occupancy Tracking
- **Current Count**: Real-time people count from ESP32 sensors
- **Capacity Percentage**: Visual representation of occupancy rate
- **Flow Rate**: People per minute (PPM) calculation
- **Status Indicators**: Safe / Warning / Critical states
- **Connection Status**: Online/Offline with visual indicators

#### Data Sources
- **WebSocket**: Primary real-time data stream (Port 81)
- **Bluetooth LE**: Alternative connectivity for close-range
- **WiFi HTTP**: Fallback polling mechanism
- **Multi-transport**: Automatic failover between sources

#### Update Frequency
- WebSocket: Real-time (< 100ms latency)
- Bluetooth: 1-second intervals
- HTTP Polling: 5-second intervals
- Database: 30-second snapshots

---

### 2. Predictive Analytics

#### Linear Regression Model
```
Prediction Algorithm:
1. Collect last 50 data points
2. Calculate slope using least squares
3. Project future value (30 minutes ahead)
4. Compute confidence (R² score)
5. Classify trend direction
```

#### Trend Classification
- **Rapidly Increasing**: Slope > 2.0 people/interval
- **Increasing**: Slope > 0.5 people/interval
- **Stable**: -0.5 < Slope < 0.5
- **Decreasing**: Slope < -0.5 people/interval
- **Rapidly Decreasing**: Slope < -2.0 people/interval

#### Confidence Scoring
- **High (80-100%)**: Strong correlation, reliable prediction
- **Medium (50-79%)**: Moderate correlation, use with caution
- **Low (0-49%)**: Weak correlation, insufficient data

#### Time-to-Full Estimation
```dart
if (slope > 0 && currentCount < maxCapacity) {
  remaining = maxCapacity - currentCount;
  minutesToFull = (remaining / slope) * intervalMinutes;
}
```

---

### 3. Statistical Analysis

#### Descriptive Statistics
- **Mean (μ)**: Average occupancy over period
- **Median**: Middle value in sorted dataset
- **Mode**: Most frequently occurring value
- **Standard Deviation (σ)**: Measure of variability
- **Variance (σ²)**: Square of standard deviation
- **Range**: Difference between max and min
- **Count**: Number of data points analyzed

#### Formulas
```
Mean: μ = Σx / n

Variance: σ² = Σ(x - μ)² / n

Standard Deviation: σ = √(σ²)

Z-Score: z = (x - μ) / σ
```

---

### 4. Anomaly Detection

#### Z-Score Method
Detects statistical outliers using standard deviations:

```dart
threshold = 2.0;  // 2 standard deviations
zScore = (value - mean) / stdDev;

if (abs(zScore) > threshold) {
  // Anomaly detected
  type = zScore > 0 ? 'spike' : 'drop';
}
```

#### Anomaly Types
- **Spike**: Sudden increase (z > +2σ)
- **Drop**: Sudden decrease (z < -2σ)
- **Sustained**: Anomaly lasting > 5 minutes
- **Transient**: Brief anomaly < 1 minute

#### Use Cases
- Detect sensor malfunctions
- Identify unusual events
- Validate data quality
- Trigger special alerts

---

### 5. Peak Hour Analysis

#### Hourly Distribution
Tracks occupancy patterns by hour of day:

```sql
SELECT 
  HOUR(timestamp) as hour,
  AVG(current_count) as avg_occupancy,
  MAX(current_count) as peak_occupancy,
  COUNT(*) as data_points
FROM occupancy_history
WHERE date = ?
GROUP BY hour
ORDER BY hour
```

#### Insights Provided
- **Busiest Hours**: Top 5 hours by average occupancy
- **Peak Times**: When maximum capacity is reached
- **Quiet Periods**: Low occupancy windows
- **Patterns**: Weekly and daily trends

#### Applications
- Staff scheduling optimization
- Maintenance window planning
- Marketing campaign timing
- Resource allocation

---

### 6. Historical Data Management

#### Database Schema

**occupancy_history**
```sql
CREATE TABLE occupancy_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  timestamp INTEGER NOT NULL,
  current_count INTEGER NOT NULL,
  max_capacity INTEGER NOT NULL,
  flow_rate_ppm REAL NOT NULL,
  status TEXT NOT NULL,
  gate_mode TEXT NOT NULL,
  device_name TEXT NOT NULL,
  wifi_rssi INTEGER,
  INDEX idx_timestamp (timestamp)
);
```

**alerts_history**
```sql
CREATE TABLE alerts_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  timestamp INTEGER NOT NULL,
  level TEXT NOT NULL,
  message TEXT NOT NULL,
  acknowledged INTEGER DEFAULT 0,
  INDEX idx_alert_timestamp (timestamp)
);
```

**analytics_cache**
```sql
CREATE TABLE analytics_cache (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  date TEXT NOT NULL UNIQUE,
  peak_occupancy INTEGER NOT NULL,
  average_occupancy REAL NOT NULL,
  total_entries INTEGER NOT NULL,
  total_exits INTEGER NOT NULL,
  busiest_hour INTEGER NOT NULL
);
```

#### Data Retention
- **Maximum Records**: 1000 data points
- **Auto-Cleanup**: Oldest records deleted when limit reached
- **Manual Clear**: User can clear all historical data
- **Export Before Clear**: Recommended to export first

---

### 7. Alert System

#### Alert Levels

**Info** (Blue)
- Normal operations
- System notifications
- Status updates
- Non-urgent information

**Warning** (Orange)
- High occupancy (80%+)
- Approaching capacity
- Sensor warnings
- Connection issues

**Critical** (Red)
- At maximum capacity
- System failures
- Safety concerns
- Immediate action required

#### Alert Triggers
```dart
// High Occupancy
if (occupancyRate >= 0.8) {
  createAlert(AlertLevel.warning, 
    "High occupancy: ${(occupancyRate * 100).toInt()}%");
}

// Critical Capacity
if (occupancyRate >= 0.95) {
  createAlert(AlertLevel.critical, 
    "Critical: Restrict entry immediately");
}

// Rapid Increase
if (trend == 'rapidly_increasing') {
  createAlert(AlertLevel.warning, 
    "Rapid increase detected: ${minutesToFull}m to full");
}
```

#### Notification System
- **Local Notifications**: Android push notifications
- **In-App Alerts**: Alert center with history
- **Acknowledgment**: Mark alerts as read
- **Persistence**: Stored in database
- **Auto-Clear**: Old alerts removed after 7 days

---

### 8. Data Export

#### Export Formats

**CSV Export**
```csv
Timestamp,Count,Capacity,Flow Rate,Status,Gate Mode
2026-05-05 14:30:00,150,200,12.5,SAFE,AUTO
2026-05-05 14:30:30,152,200,13.2,SAFE,AUTO
```

**PDF Report**
- Executive summary
- Statistical analysis
- Charts and graphs
- Peak hour analysis
- Recommendations

**JSON Export**
```json
{
  "export_date": "2026-05-05T14:30:00Z",
  "period": "2026-05-05",
  "statistics": {
    "mean": 145.5,
    "median": 148,
    "std_dev": 23.4
  },
  "data": [...]
}
```

#### Share Options
- Email attachment
- Cloud storage (Drive, Dropbox)
- Direct file save
- Print to PDF

---

### 9. Device Control

#### Gate Control Commands
```json
// Open gate
{"cmd": "open_gate"}

// Close gate
{"cmd": "close_gate"}

// Auto mode
{"cmd": "auto_mode"}
```

#### Capacity Management
```json
// Set capacity
{"type": "capacity", "value": 200}

// Reset counter
{"cmd": "reset_counter"}
```

#### System Commands
```json
// Heartbeat
{"ping": true}

// Request status
{"cmd": "get_status"}

// Reboot device
{"cmd": "reboot"}
```

---

### 10. Connectivity Options

#### WiFi Connection
1. **AP Mode**: ESP32 creates access point
   - SSID: `SmartFlow-XXXX`
   - Default IP: `192.168.4.1`
   - No password (configurable)

2. **Station Mode**: ESP32 joins existing network
   - Configure via app
   - Static or DHCP IP
   - Port 81 for WebSocket

#### Bluetooth LE
- **Service UUID**: Custom service
- **Characteristics**: Read/Write/Notify
- **Range**: Up to 10 meters
- **Power**: Low energy consumption

#### Connection Priority
1. WebSocket (if connected)
2. Bluetooth LE (if paired)
3. HTTP Polling (fallback)
4. Offline mode (cached data)

---

### 11. Theme System

#### Theme Modes
- **Light Mode**: Clean, professional, high contrast
- **Dark Mode**: OLED-friendly, reduced eye strain
- **System**: Follows device settings

#### Color Palette

**Light Theme**
```dart
Background: #F8FAFC
Card: #FFFFFF
Border: #E2E8F0
Text: #1E293B
```

**Dark Theme**
```dart
Background: #0A0E1A
Card: #111827
Border: #1F2937
Text: #E2E8F0
```

**Accent Colors** (Both themes)
```dart
Primary: #2563EB (Blue)
Secondary: #14B8A6 (Teal)
Tertiary: #8B5CF6 (Purple)
Success: #10B981 (Green)
Warning: #F59E0B (Orange)
Error: #EF4444 (Red)
```

---

### 12. Performance Optimizations

#### Database Optimization
- Indexed queries for fast retrieval
- Batch inserts for efficiency
- Lazy loading for large datasets
- Query result caching

#### UI Optimization
- Widget rebuilds minimized
- Lazy list rendering
- Image caching
- Smooth 60fps animations

#### Memory Management
- Automatic cleanup of old data
- Stream subscription disposal
- Proper widget lifecycle
- Efficient state management

---

### 13. Security Features

#### Data Protection
- Local database encryption (optional)
- Secure WebSocket connections
- Input validation
- SQL injection prevention

#### Permissions
- Runtime permission requests
- Minimal permission scope
- User consent required
- Permission status indicators

#### Privacy
- No cloud data collection
- Local-only processing
- User data control
- Export and delete options

---

### 14. Accessibility

#### Screen Reader Support
- Semantic labels
- Descriptive hints
- Proper focus order
- Announcement of changes

#### Visual Accessibility
- High contrast modes
- Scalable text
- Color-blind friendly
- Clear visual hierarchy

#### Interaction
- Large touch targets (48dp minimum)
- Keyboard navigation
- Voice control compatible
- Haptic feedback

---

### 15. Advanced Features

#### Multi-Device Support
- Connect multiple ESP32 devices
- Aggregate data from all sources
- Individual device monitoring
- Centralized control

#### Custom Thresholds
- Configurable warning levels
- Custom alert triggers
- Personalized recommendations
- Flexible capacity rules

#### Data Visualization
- Real-time charts
- Historical trends
- Comparative analysis
- Interactive graphs

---

## 🎯 Use Cases

### Venue Management
- Concert halls
- Stadiums
- Conference centers
- Shopping malls

### Safety Compliance
- Fire code compliance
- COVID-19 capacity limits
- Emergency evacuation
- Crowd control

### Business Intelligence
- Peak hour identification
- Staff optimization
- Revenue correlation
- Customer flow analysis

### Research & Education
- IoT learning platform
- Data science projects
- ML model training
- System design studies

---

**SmartFlow** - Every feature designed for intelligent monitoring
