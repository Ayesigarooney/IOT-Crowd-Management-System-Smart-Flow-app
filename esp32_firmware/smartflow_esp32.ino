/**
 * ╔══════════════════════════════════════════════════════════════════╗
 * ║              SMARTFLOW ESP32 FIRMWARE  v4.1                      ║
 * ║        Advanced Multi-Device Support & Timed Gate Control        ║
 * ║        Display: GJD1602IIC  16x2 I2C LCD                        ║
 * ╚══════════════════════════════════════════════════════════════════╝
 */

#include <Arduino.h>
#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>
#include <ArduinoJson.h>
#include <ESP32Servo.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <Preferences.h>

// ═══════════════════════════════════════════════════════════════
//  PIN DEFINITIONS
// ═══════════════════════════════════════════════════════════════
#define IR_ENTRY      16
#define IR_EXIT       32
#define SERVO_ENTRY   26
#define SERVO_EXIT    13

// GJD1602IIC uses I2C — SDA/SCL default on ESP32: GPIO 21 / GPIO 22
// I2C address is typically 0x27 (some modules use 0x3F — change if needed)
#define LCD_I2C_ADDR  0x27
#define LCD_COLS      16
#define LCD_ROWS       2

// ═══════════════════════════════════════════════════════════════
//  TIMING CONFIGURATION
// ═══════════════════════════════════════════════════════════════
const unsigned long DEFAULT_GATE_OPEN_MS = 3000;    // Default 3 seconds
const unsigned long DEFAULT_GATE_CLOSE_MS = 5000;   // Default 5 seconds
const unsigned long IR_DEBOUNCE_MS = 1500;          // Debounce

// ═══════════════════════════════════════════════════════════════
//  WIFI & SYSTEM CONFIG
// ═══════════════════════════════════════════════════════════════
const char* AP_SSID     = "SmartFlow-Crowd Management";
const char* AP_PASSWORD = "smartflow123";

// Device identification (can be configured per device)
String DEVICE_ID   = "SF-001";
String DEVICE_NAME = "Main Entrace";
String LOCATION    = "Building A - Floor 1";

#define BLE_SERVICE_UUID        "12345678-1234-1234-1234-1234567890ab"
#define BLE_CHARACTERISTIC_UUID "abcd1234-5678-1234-5678-abcdef123456"  // NOTIFY+READ  (ESP32 → App)
#define BLE_CMD_CHAR_UUID       "abcd1234-5678-1234-5678-abcdef123457"  // WRITE        (App → ESP32)

// ═══════════════════════════════════════════════════════════════
//  HARDWARE OBJECTS
// ═══════════════════════════════════════════════════════════════

// GJD1602IIC — 16 columns, 2 rows, I2C address 0x27
LiquidCrystal_I2C lcd(LCD_I2C_ADDR, LCD_COLS, LCD_ROWS);

Servo servoEntry;
Servo servoExit;
WebServer        httpServer(80);
WebSocketsServer wsServer(81);
Preferences      preferences;

// LCD display timing — refresh every 500 ms to avoid flicker
unsigned long lastLcdUpdate = 0;
const unsigned long LCD_REFRESH_MS = 500;

// ═══════════════════════════════════════════════════════════════
//  STATE VARIABLES
// ═══════════════════════════════════════════════════════════════
int      currentCount   = 0;
int      maxCapacity    = 50;
String   gateMode       = "AUTO";

// Timed gate control
unsigned long gateOpenDuration  = DEFAULT_GATE_OPEN_MS;
unsigned long gateCloseDuration = DEFAULT_GATE_CLOSE_MS;
unsigned long entryGateOpenUntil = 0;
unsigned long exitGateOpenUntil  = 0;
unsigned long entryGateCloseUntil = 0;
unsigned long exitGateCloseUntil  = 0;

// Flow rate tracking
unsigned long flowWindowStart = 0;
int           flowCountInWindow = 0;
float         flowRatePpm     = 0.0;

// IR sensor timing
unsigned long lastEntryIR = 0;
unsigned long lastExitIR  = 0;

// Broadcast timing
unsigned long lastBroadcast = 0;
const unsigned long BROADCAST_INTERVAL_MS = 2000;

// ── 1-minute sustained-full timer ────────────────────────────────────────────
unsigned long fullSinceMs        = 0;     // millis() when venue first became full
bool          venueWasFull       = false; // tracks previous full state
bool          fullMinuteAlerted  = false; // fires once per full event
const unsigned long FULL_ALERT_DELAY_MS = 60000UL; // 1 minute

// Gate log
#define GATE_LOG_SIZE 10
String gateLog[GATE_LOG_SIZE];
int    gateLogHead = 0;
int    gateLogCount = 0;

// Gate states
bool entryGateOpen = false;
bool exitGateOpen  = false;
bool entryGateForcedClosed = false;
bool exitGateForcedClosed  = false;

// Connection tracking
uint8_t connectedClients = 0;
int wifiRssi = 0;

// BLE
BLEServer*         bleServer            = nullptr;
BLECharacteristic* bleCharacteristic    = nullptr;  // state: NOTIFY+READ
BLECharacteristic* bleCmdCharacteristic = nullptr;  // commands: WRITE
bool               bleClientConnected   = false;

// Alert thresholds (configurable)
float highOccupancyThreshold = 0.8;    // 80%
float criticalOccupancyThreshold = 0.95; // 95%
float highFlowRateThreshold = 50.0;    // 50 PPM

// ═══════════════════════════════════════════════════════════════
//  HELPERS & LOGIC
// ═══════════════════════════════════════════════════════════════

String computeStatus() {
  float occupancyRate = (float)currentCount / maxCapacity;
  
  if (occupancyRate >= criticalOccupancyThreshold) return "CRITICAL";
  if (occupancyRate >= highOccupancyThreshold) return "WARNING";
  return "SAFE";
}

String computeRecommendation() {
  float occupancyRate = (float)currentCount / maxCapacity;
  
  if (occupancyRate >= criticalOccupancyThreshold) {
    return "🚨 Critical: Restrict entry immediately";
  } else if (occupancyRate >= highOccupancyThreshold) {
    return "⚠️ High occupancy: Monitor closely";
  } else if (flowRatePpm > highFlowRateThreshold) {
    return "📈 High flow rate detected";
  }
  return "✓ Normal operations";
}

int estimateMinutesToFull() {
  if (flowRatePpm <= 0 || currentCount >= maxCapacity) return -1;
  
  int remaining = maxCapacity - currentCount;
  float minutesToFull = remaining / flowRatePpm;
  
  return (int)minutesToFull;
}

String buildStateJson() {
  JsonDocument doc;
  
  doc["device_id"] = DEVICE_ID;
  doc["device_name"] = DEVICE_NAME;
  doc["location"] = LOCATION;
  doc["current_count"] = currentCount;
  doc["max_capacity"] = maxCapacity;
  doc["flow_rate_ppm"] = round(flowRatePpm * 10.0) / 10.0;
  doc["status"] = computeStatus();
  doc["gate_mode"] = gateMode;
  doc["entry_gate_open"] = entryGateOpen;
  doc["exit_gate_open"] = exitGateOpen;
  doc["entry_gate_forced_closed"] = entryGateForcedClosed;
  doc["exit_gate_forced_closed"] = exitGateForcedClosed;
  doc["recommendation"] = computeRecommendation();
  doc["estimated_minutes_to_full"] = estimateMinutesToFull();
  doc["wifi_rssi"] = wifiRssi;
  doc["connected_clients"] = connectedClients;
  doc["uptime_seconds"] = millis() / 1000;
  
  // Thresholds
  doc["high_occupancy_threshold"] = highOccupancyThreshold;
  doc["critical_occupancy_threshold"] = criticalOccupancyThreshold;
  doc["high_flow_rate_threshold"] = highFlowRateThreshold;
  
  // Gate timing
  doc["gate_open_duration_ms"] = gateOpenDuration;
  doc["gate_close_duration_ms"] = gateCloseDuration;
  
  // Gate log
  JsonArray logArr = doc["gate_log"].to<JsonArray>();
  int idx = gateLogHead;
  for (int i = 0; i < min(gateLogCount, GATE_LOG_SIZE); i++) {
    idx = (idx - 1 + GATE_LOG_SIZE) % GATE_LOG_SIZE;
    logArr.add(gateLog[idx]);
  }
  
  String out;
  serializeJson(doc, out);
  return out;
}

void broadcastState() {
  // WebSocket — send to all connected WiFi clients
  if (connectedClients > 0) {
    String state = buildStateJson();
    wsServer.broadcastTXT(state);
  }
  // BLE — notify connected Bluetooth client
  if (bleCharacteristic && bleClientConnected) {
    String state = buildStateJson();
    bleCharacteristic->setValue(state.c_str());
    bleCharacteristic->notify();
  }
}

void broadcastAlert(const char* type, const char* level, const String& message) {
  JsonDocument doc;
  doc["type"]       = "alert";
  doc["alert_type"] = type;
  doc["level"]      = level;
  doc["message"]    = message;
  doc["timestamp"]  = millis();
  doc["device_id"]  = DEVICE_ID;
  doc["device_name"]= DEVICE_NAME;

  String json;
  serializeJson(doc, json);

  // Send over WebSocket to all WiFi clients
  wsServer.broadcastTXT(json);

  // Send over BLE to connected Bluetooth client
  if (bleCharacteristic && bleClientConnected) {
    bleCharacteristic->setValue(json.c_str());
    bleCharacteristic->notify();
  }

  Serial.printf("[ALERT] %s - %s: %s\n", level, type, message.c_str());
}

// ─────────────────────────────────────────────────────────────────────────────
//  LCD DISPLAY HELPER
// ─────────────────────────────────────────────────────────────────────────────

// Pad or truncate a String to exactly `width` characters
String lcdPad(String s, int width) {
  while ((int)s.length() < width) s += ' ';
  if ((int)s.length() > width) s = s.substring(0, width);
  return s;
}

// Scroll state for the 1-minute full alert
static unsigned long lastScrollMs  = 0;
static int           scrollOffset  = 0;
const  unsigned long SCROLL_DELAY  = 400; // ms per scroll step
const  char*         FULL_MSG      = "  *** VENUE FULL 1+ MIN *** FREE UP SPACE NOW ***  ";

void updateLCD() {
  // ── 1-minute sustained-full: scrolling alert on both lines ───────────────
  if (fullMinuteAlerted && currentCount >= maxCapacity) {
    unsigned long now = millis();
    if (now - lastScrollMs >= SCROLL_DELAY) {
      lastScrollMs = now;
      scrollOffset = (scrollOffset + 1) % strlen(FULL_MSG);
    }

    // Build a 16-char window into the scrolling message
    String scrollLine = "";
    for (int i = 0; i < LCD_COLS; i++) {
      scrollLine += FULL_MSG[(scrollOffset + i) % strlen(FULL_MSG)];
    }

    // Count/time line
    unsigned long secsOver = (millis() - fullSinceMs) / 1000;
    unsigned long minsOver = secsOver / 60;
    String timeLine = "FULL " + String(minsOver) + "m" +
                      String(secsOver % 60) + "s " +
                      String(currentCount) + "/" + String(maxCapacity);
    timeLine = lcdPad(timeLine, LCD_COLS);

    lcd.setCursor(0, 0); lcd.print(scrollLine);
    lcd.setCursor(0, 1); lcd.print(timeLine);
    return;
  }

  // ── Normal display ────────────────────────────────────────────────────────
  String status = computeStatus();

  String tag;
  if (currentCount >= maxCapacity)      tag = "FULL";
  else if (status == "CRITICAL")        tag = "CRIT";
  else if (status == "WARNING")         tag = "WARN";
  else                                  tag = "SAFE";

  String name = DEVICE_NAME;
  if ((int)name.length() > LCD_COLS - 5) name = name.substring(0, LCD_COLS - 5);
  String line0 = lcdPad(name, LCD_COLS - 5) + " " + tag;

  String countStr = "Cnt:" + String(currentCount) + "/" + String(maxCapacity);
  String flowStr  = String(flowRatePpm, 1) + "p";
  int gap = LCD_COLS - (int)countStr.length() - (int)flowStr.length();
  String line1 = countStr;
  for (int i = 0; i < gap; i++) line1 += ' ';
  line1 += flowStr;
  line1 = lcdPad(line1, LCD_COLS);

  if (currentCount >= maxCapacity) {
    line0 = lcdPad("** VENUE FULL **", LCD_COLS);
    line1 = lcdPad("Cnt:" + String(currentCount) + "/" + String(maxCapacity) + " STOP", LCD_COLS);
  }

  lcd.setCursor(0, 0); lcd.print(line0);
  lcd.setCursor(0, 1); lcd.print(line1);
}

void lcdSplash() {
  lcd.clear();
  lcd.setCursor(0, 0); lcd.print(lcdPad("SmartFlow v4.1", LCD_COLS));
  lcd.setCursor(0, 1); lcd.print(lcdPad("Initialising...", LCD_COLS));
}

void lcdReady() {
  lcd.clear();
  lcd.setCursor(0, 0); lcd.print(lcdPad("SmartFlow READY", LCD_COLS));
  lcd.setCursor(0, 1); lcd.print(lcdPad(DEVICE_NAME, LCD_COLS));
  delay(1500);
  updateLCD();
}

void addGateLog(const String& entry) {
  String stamped = String(millis() / 1000) + "s - " + entry;
  gateLog[gateLogHead] = stamped;
  gateLogHead = (gateLogHead + 1) % GATE_LOG_SIZE;
  if (gateLogCount < GATE_LOG_SIZE) gateLogCount++;
}

void openGateForDuration(Servo& servo, const char* label, bool& flagRef, 
                         unsigned long& openUntil, unsigned long duration) {
  Serial.printf("[SERVO] Opening %s for %lums\n", label, duration);
  flagRef = true;
  openUntil = millis() + duration;
  servo.write(90);
  broadcastState();
}

void closeGateForDuration(Servo& servo, const char* label, bool& flagRef,
                          bool& forcedClosedFlag, unsigned long& closeUntil, 
                          unsigned long duration) {
  Serial.printf("[SERVO] Closing %s for %lums\n", label, duration);
  flagRef = false;
  forcedClosedFlag = true;
  closeUntil = millis() + duration;
  servo.write(0);
  broadcastState();
}

// ═══════════════════════════════════════════════════════════════
//  COMMAND & EVENT HANDLERS
// ═══════════════════════════════════════════════════════════════

void handleCommand(uint8_t clientNum, const String& payload) {
  JsonDocument doc;
  DeserializationError error = deserializeJson(doc, payload);
  
  if (error) {
    Serial.printf("[ERROR] JSON parse failed: %s\n", error.c_str());
    return;
  }
  
  // Open gate with custom duration
  if (doc["cmd"] == "open_gate") {
    unsigned long duration = doc["duration_ms"] | gateOpenDuration;
    String gate = doc["gate"] | "entry";
    
    if (gate == "entry") {
      openGateForDuration(servoEntry, "Entry", entryGateOpen, entryGateOpenUntil, duration);
      addGateLog("Manual open: Entry (" + String(duration) + "ms)");
    } else if (gate == "exit") {
      openGateForDuration(servoExit, "Exit", exitGateOpen, exitGateOpenUntil, duration);
      addGateLog("Manual open: Exit (" + String(duration) + "ms)");
    }
  }
  
  // Close gate with custom duration
  else if (doc["cmd"] == "close_gate") {
    unsigned long duration = doc["duration_ms"] | gateCloseDuration;
    String gate = doc["gate"] | "entry";
    
    if (gate == "entry") {
      closeGateForDuration(servoEntry, "Entry", entryGateOpen, entryGateForcedClosed, 
                          entryGateCloseUntil, duration);
      addGateLog("Manual close: Entry (" + String(duration) + "ms)");
    } else if (gate == "exit") {
      closeGateForDuration(servoExit, "Exit", exitGateOpen, exitGateForcedClosed,
                          exitGateCloseUntil, duration);
      addGateLog("Manual close: Exit (" + String(duration) + "ms)");
    }
  }
  
  // Set capacity
  else if (doc["type"] == "capacity") {
    maxCapacity = doc["value"];
    addGateLog("Capacity set: " + String(maxCapacity));
    updateLCD();
    broadcastState();
    preferences.putInt("maxCapacity", maxCapacity);
  }
  
  // Reset counter
  else if (doc["cmd"] == "reset_counter") {
    currentCount = 0;
    addGateLog("Counter reset");
    updateLCD();
    broadcastState();
  }
  
  // Configure gate timing
  else if (doc["cmd"] == "set_gate_timing") {
    if (doc.containsKey("open_duration_ms")) {
      gateOpenDuration = doc["open_duration_ms"];
      preferences.putULong("gateOpenDur", gateOpenDuration);
    }
    if (doc.containsKey("close_duration_ms")) {
      gateCloseDuration = doc["close_duration_ms"];
      preferences.putULong("gateCloseDur", gateCloseDuration);
    }
    addGateLog("Gate timing updated");
    broadcastState();
  }
  
  // Configure alert thresholds
  else if (doc["cmd"] == "set_thresholds") {
    if (doc.containsKey("high_occupancy")) {
      highOccupancyThreshold = doc["high_occupancy"];
      preferences.putFloat("highOccThresh", highOccupancyThreshold);
    }
    if (doc.containsKey("critical_occupancy")) {
      criticalOccupancyThreshold = doc["critical_occupancy"];
      preferences.putFloat("critOccThresh", criticalOccupancyThreshold);
    }
    if (doc.containsKey("high_flow_rate")) {
      highFlowRateThreshold = doc["high_flow_rate"];
      preferences.putFloat("highFlowThresh", highFlowRateThreshold);
    }
    addGateLog("Thresholds updated");
    broadcastState();
  }
  
  // Configure device info
  else if (doc["cmd"] == "set_device_info") {
    if (doc.containsKey("device_id")) {
      DEVICE_ID = doc["device_id"].as<String>();
      preferences.putString("deviceId", DEVICE_ID);
    }
    if (doc.containsKey("device_name")) {
      DEVICE_NAME = doc["device_name"].as<String>();
      preferences.putString("deviceName", DEVICE_NAME);
    }
    if (doc.containsKey("location")) {
      LOCATION = doc["location"].as<String>();
      preferences.putString("location", LOCATION);
    }
    addGateLog("Device info updated");
    broadcastState();
  }
  
  // Ping/heartbeat
  else if (doc["ping"]) {
    // Just respond with current state
    broadcastState();
  }
}

void onWebSocketEvent(uint8_t clientNum, WStype_t type, uint8_t* payload, size_t length) {
  if (type == WStype_CONNECTED) {
    connectedClients++;
    Serial.printf("[WS] Client #%u connected\n", clientNum);
    String state = buildStateJson();
    wsServer.sendTXT(clientNum, state);
    broadcastAlert("CONNECTION", "info", "Client connected to SmartFlow");

  } else if (type == WStype_DISCONNECTED) {
    if (connectedClients > 0) connectedClients--;
    Serial.printf("[WS] Client #%u disconnected\n", clientNum);

  } else if (type == WStype_TEXT) {
    handleCommand(clientNum, String((char*)payload));
  }
}

// ── HTTP /status endpoint — used by WiFi scan screen HTTP fallback ──────────
void setupHttpServer() {
  httpServer.on("/status", HTTP_GET, []() {
    httpServer.sendHeader("Access-Control-Allow-Origin", "*");
    httpServer.send(200, "application/json", buildStateJson());
  });

  httpServer.on("/cmd", HTTP_POST, []() {
    if (httpServer.hasArg("plain")) {
      handleCommand(255, httpServer.arg("plain"));
      httpServer.sendHeader("Access-Control-Allow-Origin", "*");
      httpServer.send(200, "application/json", buildStateJson());
    } else {
      httpServer.send(400, "text/plain", "Missing body");
    }
  });

  httpServer.begin();
  Serial.println("[HTTP] Server started on port 80");
}

// ═══════════════════════════════════════════════════════════════
//  BLE LOGIC
// ═══════════════════════════════════════════════════════════════

// ── Server connection callbacks ───────────────────────────────
class MyBLEServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer* pServer) override {
    bleClientConnected = true;
    Serial.println("[BLE] Client connected");
    // Push current state immediately on connect
    if (bleCharacteristic) {
      String state = buildStateJson();
      bleCharacteristic->setValue(state.c_str());
      bleCharacteristic->notify();
    }
  }

  void onDisconnect(BLEServer* pServer) override {
    bleClientConnected = false;
    Serial.println("[BLE] Client disconnected — restarting advertising");
    delay(500);
    BLEDevice::startAdvertising();
  }
};

// ── Command characteristic write callback (App → ESP32) ───────
// Receives JSON commands from the Flutter app over BLE WRITE.
// Reuses the same handleCommand() used by WebSocket so behaviour
// is identical regardless of transport.
class BLECommandCallback : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* pChar) override {
    String payload = pChar->getValue();  // Arduino String
    payload.trim();
    if (payload.length() == 0) return;

    Serial.printf("[BLE CMD] Received: %s\n", payload.c_str());

    // 0 = dummy client number (not used for BLE path)
    handleCommand(0, payload);

    // Push updated state back immediately after command executes
    if (bleCharacteristic && bleClientConnected) {
      String state = buildStateJson();
      bleCharacteristic->setValue(state.c_str());
      bleCharacteristic->notify();
    }
  }
};

void startBLE() {
  // Init with device name visible during BLE scan
  BLEDevice::init(("SmartFlow-" + DEVICE_ID).c_str());
  bleServer = BLEDevice::createServer();
  bleServer->setCallbacks(new MyBLEServerCallbacks());

  // numHandles=8 — needed when a service has more than one characteristic
  BLEService* service = bleServer->createService(BLEUUID(BLE_SERVICE_UUID), 8);

  // ── State characteristic: READ + NOTIFY  (ESP32 → App) ───────
  bleCharacteristic = service->createCharacteristic(
    BLE_CHARACTERISTIC_UUID,
    BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY
  );
  bleCharacteristic->addDescriptor(new BLE2902());

  // ── Command characteristic: WRITE  (App → ESP32) ─────────────
  bleCmdCharacteristic = service->createCharacteristic(
    BLE_CMD_CHAR_UUID,
    BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR
  );
  bleCmdCharacteristic->setCallbacks(new BLECommandCallback());

  service->start();

  // Advertise with scan response so the device name is visible
  BLEAdvertising* pAdv = BLEDevice::getAdvertising();
  pAdv->addServiceUUID(BLE_SERVICE_UUID);
  pAdv->setScanResponse(true);
  pAdv->setMinPreferred(0x06);
  pAdv->setMinPreferred(0x12);
  BLEDevice::startAdvertising();

  Serial.println("[BLE] Advertising started");
  Serial.println("[BLE]  State UUID : " BLE_CHARACTERISTIC_UUID);
  Serial.println("[BLE]  Cmd   UUID : " BLE_CMD_CHAR_UUID);
}

// Called from loop() and IR handlers to push live state to BLE client.
// broadcastState() already calls this internally, but keeping it as a
// separate function lets IR handlers call it without double-sending WS.
void updateBLECharacteristic() {
  if (bleCharacteristic && bleClientConnected) {
    String val = buildStateJson();
    bleCharacteristic->setValue(val.c_str());
    bleCharacteristic->notify();
  }
}

// ═══════════════════════════════════════════════════════════════
//  PREFERENCES & PERSISTENCE
// ═══════════════════════════════════════════════════════════════

void loadPreferences() {
  preferences.begin("smartflow", false);
  
  maxCapacity = preferences.getInt("maxCapacity", 50);
  gateOpenDuration = preferences.getULong("gateOpenDur", DEFAULT_GATE_OPEN_MS);
  gateCloseDuration = preferences.getULong("gateCloseDur", DEFAULT_GATE_CLOSE_MS);
  
  highOccupancyThreshold = preferences.getFloat("highOccThresh", 0.8);
  criticalOccupancyThreshold = preferences.getFloat("critOccThresh", 0.95);
  highFlowRateThreshold = preferences.getFloat("highFlowThresh", 50.0);
  
  DEVICE_ID = preferences.getString("deviceId", "SF-001");
  DEVICE_NAME = preferences.getString("deviceName", "Main Entrance");
  LOCATION = preferences.getString("location", "Building A - Floor 1");
  
  Serial.println("[PREFS] Loaded from flash");
  Serial.printf("  Device: %s (%s)\n", DEVICE_NAME.c_str(), DEVICE_ID.c_str());
  Serial.printf("  Location: %s\n", LOCATION.c_str());
  Serial.printf("  Capacity: %d\n", maxCapacity);
}

// ═══════════════════════════════════════════════════════════════
//  SETUP & LOOP
// ═══════════════════════════════════════════════════════════════

void setup() {
  Serial.begin(115200);
  Serial.println("\n\n╔══════════════════════════════════════╗");
  Serial.println("║     SMARTFLOW ESP32 v4.0             ║");
  Serial.println("║  Advanced Multi-Device Support       ║");
  Serial.println("╚══════════════════════════════════════╝\n");
  
  // Load saved preferences
  loadPreferences();
  
  // Setup pins
  pinMode(IR_ENTRY, INPUT_PULLUP);
  pinMode(IR_EXIT,  INPUT_PULLUP);
  
  // Setup servos
  ESP32PWM::allocateTimer(0);
  servoEntry.attach(SERVO_ENTRY, 500, 2400);
  servoExit.attach(SERVO_EXIT, 500, 2400);
  servoEntry.write(0);
  servoExit.write(0);
  
  // ── LCD init (GJD1602IIC via I2C) ─────────────────────────────────────────
  Wire.begin();                  // SDA=21, SCL=22 (ESP32 defaults)
  lcd.init();
  lcd.backlight();               // Turn on backlight
  lcdSplash();                   // Show splash screen while rest of setup runs
  
  // Setup WiFi AP
  WiFi.softAP(AP_SSID, AP_PASSWORD);
  IPAddress IP = WiFi.softAPIP();
  Serial.printf("[WiFi] AP started: %s\n", AP_SSID);
  Serial.printf("[WiFi] IP address: %s\n", IP.toString().c_str());
  
  // Start WebSocket server
  wsServer.begin();
  wsServer.onEvent(onWebSocketEvent);
  Serial.println("[WS] WebSocket server started on port 81");

  // Start HTTP server (port 80) — /status and /cmd endpoints
  setupHttpServer();
  
  // Start BLE
  startBLE();

  // Show ready screen then switch to live display
  lcdReady();

  Serial.println("\n[SYSTEM] SmartFlow ready!");
  Serial.printf("[SYSTEM] Device: %s (%s)\n", DEVICE_NAME.c_str(), DEVICE_ID.c_str());
  Serial.printf("[SYSTEM] Location: %s\n", LOCATION.c_str());
}

void loop() {
  wsServer.loop();
  httpServer.handleClient();  // serve HTTP /status and /cmd requests
  unsigned long now = millis();
  
  // Update WiFi RSSI
  wifiRssi = WiFi.RSSI();
  
  // Check if entry gate should close (after timed open)
  if (entryGateOpen && now >= entryGateOpenUntil) {
    servoEntry.write(0);
    entryGateOpen = false;
    Serial.println("[SERVO] Entry gate auto-closed");
    broadcastState();
  }
  
  // Check if exit gate should close (after timed open)
  if (exitGateOpen && now >= exitGateOpenUntil) {
    servoExit.write(0);
    exitGateOpen = false;
    Serial.println("[SERVO] Exit gate auto-closed");
    broadcastState();
  }
  
  // Check if entry gate forced close period ended
  if (entryGateForcedClosed && now >= entryGateCloseUntil) {
    entryGateForcedClosed = false;
    Serial.println("[SERVO] Entry gate force-close ended");
    broadcastState();
  }
  
  // Check if exit gate forced close period ended
  if (exitGateForcedClosed && now >= exitGateCloseUntil) {
    exitGateForcedClosed = false;
    Serial.println("[SERVO] Exit gate force-close ended");
    broadcastState();
  }
  
  // ── 1-minute sustained-full timer ──────────────────────────────────────────
  bool venueIsFull = (currentCount >= maxCapacity);

  if (venueIsFull && !venueWasFull) {
    // Venue just became full — start the timer
    fullSinceMs       = now;
    fullMinuteAlerted = false;
    venueWasFull      = true;
    Serial.println("[FULL] Venue full — 1-minute timer started");
  }

  if (!venueIsFull && venueWasFull) {
    // Venue is no longer full — reset everything
    venueWasFull      = false;
    fullMinuteAlerted = false;
    fullSinceMs       = 0;
    scrollOffset      = 0;
    Serial.println("[FULL] Venue no longer full — timer reset");
  }

  if (venueIsFull && !fullMinuteAlerted &&
      (now - fullSinceMs) >= FULL_ALERT_DELAY_MS) {
    // 1 minute has elapsed while still full
    fullMinuteAlerted = true;
    scrollOffset      = 0;

    // Broadcast a special alert to the app (WebSocket + BLE)
    broadcastAlert("FULL_1MIN", "critical",
      "Venue has been at maximum capacity for over 1 minute. "
      "Please free up space immediately. Count: " +
      String(currentCount) + "/" + String(maxCapacity));

    Serial.println("[FULL] 1-minute full alert fired!");
  }

  // ENTRY DETECTION
  if (digitalRead(IR_ENTRY) == LOW && (now - lastEntryIR) > IR_DEBOUNCE_MS) {
    lastEntryIR = now;
    
    // Check if gate is not forced closed
    if (!entryGateForcedClosed) {
      if (currentCount < maxCapacity) {
        currentCount++;
        flowCountInWindow++;
        addGateLog("Entry: " + String(currentCount));
        updateLCD();
        updateBLECharacteristic();
        
        // Open gate for configured duration
        openGateForDuration(servoEntry, "Entry", entryGateOpen, 
                           entryGateOpenUntil, gateOpenDuration);
        
        // Check for threshold alerts
        float occupancyRate = (float)currentCount / maxCapacity;
        if (occupancyRate >= criticalOccupancyThreshold) {
          broadcastAlert("OCCUPANCY", "critical", 
                        "Critical capacity reached: " + String((int)(occupancyRate * 100)) + "%");
        } else if (occupancyRate >= highOccupancyThreshold) {
          broadcastAlert("OCCUPANCY", "warning",
                        "High occupancy: " + String((int)(occupancyRate * 100)) + "%");
        }
        
      } else {
        broadcastAlert("FULL", "critical", "Entry denied - Venue at maximum capacity");
        Serial.println("[ENTRY] Denied - FULL");
      }
    } else {
      Serial.println("[ENTRY] Denied - Gate forced closed");
    }
  }
  
  // EXIT DETECTION
  if (digitalRead(IR_EXIT) == LOW && (now - lastExitIR) > IR_DEBOUNCE_MS) {
    lastExitIR = now;
    
    // Check if gate is not forced closed
    if (!exitGateForcedClosed) {
      if (currentCount > 0) {
        currentCount--;
        addGateLog("Exit: " + String(currentCount));
        updateLCD();
        updateBLECharacteristic();
        
        // Open gate for configured duration
        openGateForDuration(servoExit, "Exit", exitGateOpen,
                           exitGateOpenUntil, gateOpenDuration);
      }
    } else {
      Serial.println("[EXIT] Denied - Gate forced closed");
    }
  }
  
  // Periodic state broadcast — WebSocket + BLE (both handled inside broadcastState)
  if (now - lastBroadcast >= BROADCAST_INTERVAL_MS) {
    lastBroadcast = now;
    broadcastState();
  }

  // Periodic LCD refresh (every 500 ms — keeps flow rate live)
  if (now - lastLcdUpdate >= LCD_REFRESH_MS) {
    lastLcdUpdate = now;
    updateLCD();
  }
  
  // Flow rate calculation (every minute)
  if (now - flowWindowStart >= 60000) {
    flowRatePpm = (float)flowCountInWindow;
    
    // Check for high flow rate alert
    if (flowRatePpm > highFlowRateThreshold) {
      broadcastAlert("FLOW_RATE", "warning",
                    "High flow rate detected: " + String((int)flowRatePpm) + " PPM");
    }
    
    flowCountInWindow = 0;
    flowWindowStart = now;
  }
}
