// Smart House 1 - Subsistem Jemuran & Lampu (ESP32)
// Kontrak topik & payload: backend/docs/MQTT_TOPICS.md
// Library: PubSubClient (Nick O'Leary), ESP32Servo, ArduinoJson 7
// Sebelum upload: salin secrets.example.h menjadi secrets.h lalu isi.
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <PubSubClient.h>
#include <ESP32Servo.h>
#include <ArduinoJson.h>
#include "secrets.h"

// ================= TOPIC =================
#define ROOT "smarthouse/" HOUSE_ID
const char* T_TELEMETRY = ROOT "/laundry_light/telemetry";
const char* T_STATUS    = ROOT "/laundry_light/status";  // retained: online / offline (LWT)
#define T_CLOTHESLINE ROOT "/device/clothesline"         // + /set, /ack, /state
#define T_LAMP        ROOT "/device/house_lamp"

// ================= PIN =================
const int LED_PIN[2] = {25, 26};           // tamu, dapur
const int servoPin = 18;
const int sensorPin = 34;

// ================= SERVO & SENSOR =================
const int POS_LUAR = 20;
const int POS_MASUK = 100;

// Nilai tinggi = basah. Dua batas beda (hysteresis) biar servo ga bolak-balik.
// Kalibrasi sendiri lewat Serial Monitor.
const int BATAS_BASAH = 1800;
const int BATAS_KERING = 1200;

Servo myServo;
WiFiClientSecure net;
PubSubClient mqtt(net);

bool lampuNyala = false;     // kedua LED = satu perangkat "house_lamp" di aplikasi
bool jemuranDiLuar = true;
bool autoMode = true;
bool basah = false;
int nilaiSensor = 0;

unsigned long tSensor = 0, tTelemetry = 0, tReconnect = 0;

// ================= AKTUATOR =================
void setLampu(bool on) {
  lampuNyala = on;
  for (int pin : LED_PIN) digitalWrite(pin, on ? HIGH : LOW);
}

void setJemuran(bool masuk) {
  myServo.write(masuk ? POS_MASUK : POS_LUAR);
  jemuranDiLuar = !masuk;
}

// ================= PUBLISH =================
void publishJson(const char* topic, const JsonDocument& doc) {
  char buf[256];
  serializeJson(doc, buf, sizeof(buf));
  if (!mqtt.publish(topic, buf)) Serial.printf("[MQTT] Gagal publish %s\n", topic);
}

void publishTelemetry() {
  JsonDocument doc;
  doc["rain_raw"] = nilaiSensor;
  doc["wet"] = basah;
  publishJson(T_TELEMETRY, doc);
}

// active = true berarti jemuran di luar / lampu menyala. source: auto | boot
void publishStateJemuran(const char* source) {
  JsonDocument doc;
  doc["active"] = jemuranDiLuar;
  doc["auto_mode"] = autoMode;
  doc["source"] = source;
  publishJson(T_CLOTHESLINE "/state", doc);
}

void publishStateLampu(const char* source) {
  JsonDocument doc;
  doc["active"] = lampuNyala;
  doc["auto_mode"] = false;
  doc["source"] = source;
  publishJson(T_LAMP "/state", doc);
}

// ================= PERINTAH DARI APLIKASI =================
void onMessage(char* topic, byte* payload, unsigned int len) {
  JsonDocument cmd;
  if (deserializeJson(cmd, payload, len) || !cmd["command_id"].is<const char*>()) {
    Serial.printf("[MQTT] Perintah tidak valid di %s\n", topic);
    return;
  }

  JsonDocument ack;
  ack["command_id"] = cmd["command_id"];
  ack["ok"] = true;

  // active & auto_mode opsional: ubah hanya yang dikirim.
  if (strcmp(topic, T_CLOTHESLINE "/set") == 0) {
    if (cmd["active"].is<bool>()) setJemuran(!cmd["active"].as<bool>());
    if (cmd["auto_mode"].is<bool>()) autoMode = cmd["auto_mode"].as<bool>();
    ack["active"] = jemuranDiLuar;
    ack["auto_mode"] = autoMode;
    publishJson(T_CLOTHESLINE "/ack", ack);
  } else if (strcmp(topic, T_LAMP "/set") == 0) {
    if (cmd["auto_mode"] == true) {
      // Rangkaian ini tidak punya sensor cahaya, jadi jangan berpura-pura berhasil.
      ack["ok"] = false;
      ack["error"] = "Lampu belum punya mode otomatis";
    } else if (cmd["active"].is<bool>()) {
      setLampu(cmd["active"].as<bool>());
    }
    ack["active"] = lampuNyala;
    ack["auto_mode"] = false;
    publishJson(T_LAMP "/ack", ack);
  }
}

// ================= KONEKSI =================
void connectMqtt() {
  if (WiFi.status() != WL_CONNECTED || mqtt.connected()) return;
  if (tReconnect != 0 && millis() - tReconnect < 5000) return;

  String cid = "esp32-jemuran-" + String((uint32_t)ESP.getEfuseMac(), HEX);
  if (mqtt.connect(cid.c_str(), MQTT_USER, MQTT_PASS, T_STATUS, 1, true, "offline")) {
    Serial.printf("[MQTT] Terhubung, IP ESP32: %s\n", WiFi.localIP().toString().c_str());
    mqtt.publish(T_STATUS, "online", true);
    mqtt.subscribe(T_CLOTHESLINE "/set", 1);
    mqtt.subscribe(T_LAMP "/set", 1);
    publishStateJemuran("boot");
    publishStateLampu("boot");
  } else {
    char err[100] = "";
    net.lastError(err, sizeof(err));
    Serial.printf("[MQTT] Gagal, rc=%d %s\n", mqtt.state(), err);
  }
  tReconnect = millis();  // setelah percobaan: koneksi TLS yang gagal bisa makan beberapa detik
}

// ================= SETUP =================
void setup() {
  Serial.begin(115200);

  for (int pin : LED_PIN) pinMode(pin, OUTPUT);
  setLampu(false);

  myServo.setPeriodHertz(50);
  myServo.attach(servoPin, 500, 2400);
  setJemuran(false);

  // Tidak menunggu WiFi: jemuran otomatis harus tetap jalan walau jaringan mati.
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASS);

  net.setCACert(BROKER_CA);
  net.setConnectionTimeout(3000);  // ms
  net.setHandshakeTimeout(5);      // detik
  mqtt.setServer(MQTT_HOST, 8883);
  mqtt.setCallback(onMessage);
  mqtt.setBufferSize(512);
}

// ================= LOOP =================
void loop() {
  connectMqtt();
  mqtt.loop();

  // Baca sensor tiap 500 ms (rata-rata 5 sampel biar stabil)
  if (millis() - tSensor >= 500) {
    tSensor = millis();

    long sum = 0;
    for (int i = 0; i < 5; i++) sum += analogRead(sensorPin);
    nilaiSensor = sum / 5;
    if (nilaiSensor > BATAS_BASAH) basah = true;
    else if (nilaiSensor < BATAS_KERING) basah = false;
    Serial.printf("Sensor hujan: %d | jemuran: %s\n", nilaiSensor, jemuranDiLuar ? "luar" : "masuk");

    if (autoMode) {
      if (nilaiSensor > BATAS_BASAH && jemuranDiLuar) {
        setJemuran(true);
        publishStateJemuran("auto");
      } else if (nilaiSensor < BATAS_KERING && !jemuranDiLuar) {
        setJemuran(false);
        publishStateJemuran("auto");
      }
    }
  }

  // Kirim telemetri berkala tiap 5 detik
  if (millis() - tTelemetry >= 5000) {
    tTelemetry = millis();
    if (mqtt.connected()) publishTelemetry();
  }
}
