// Smart House 1 - Subsistem Parkiran: Pintu Garasi (ESP32)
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
const char* T_TELEMETRY = ROOT "/parking/telemetry";
const char* T_STATUS    = ROOT "/parking/status";  // retained: online / offline (LWT)
#define T_GATE ROOT "/device/parking_gate"         // + /set, /ack, /state

// ================= SERVO =================
const int pinServo = 13;
const int posisiTutup = 0;
const int posisiBuka = 90;

Servo servoGarasi;
WiFiClientSecure net;
PubSubClient mqtt(net);

bool pintuTerbuka = false;
unsigned long tTelemetry = 0, tReconnect = 0;

void setPintu(bool buka) {
  servoGarasi.write(buka ? posisiBuka : posisiTutup);
  pintuTerbuka = buka;
  Serial.println(buka ? "Pintu Garasi Terbuka (90 derajat)" : "Pintu Garasi Tertutup (0 derajat)");
}

// ================= PUBLISH =================
void publishJson(const char* topic, const JsonDocument& doc) {
  char buf[256];
  serializeJson(doc, buf, sizeof(buf));
  if (!mqtt.publish(topic, buf)) Serial.printf("[MQTT] Gagal publish %s\n", topic);
}

// active = true berarti pintu terbuka. source: manual | boot
void publishState(const char* source) {
  JsonDocument doc;
  doc["active"] = pintuTerbuka;
  doc["auto_mode"] = false;
  doc["source"] = source;
  publishJson(T_GATE "/state", doc);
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
  if (cmd["auto_mode"] == true) {
    // Rangkaian ini tidak punya sensor kendaraan, jadi jangan berpura-pura berhasil.
    ack["ok"] = false;
    ack["error"] = "Pintu garasi belum punya mode otomatis";
  } else if (cmd["active"].is<bool>()) {
    setPintu(cmd["active"].as<bool>());
  }
  ack["active"] = pintuTerbuka;
  ack["auto_mode"] = false;
  publishJson(T_GATE "/ack", ack);
}

// ================= KONEKSI =================
void connectMqtt() {
  if (WiFi.status() != WL_CONNECTED || mqtt.connected()) return;
  if (tReconnect != 0 && millis() - tReconnect < 5000) return;

  String cid = "esp32-garasi-" + String((uint32_t)ESP.getEfuseMac(), HEX);
  if (mqtt.connect(cid.c_str(), MQTT_USER, MQTT_PASS, T_STATUS, 1, true, "offline")) {
    Serial.printf("[MQTT] Terhubung, IP ESP32: %s\n", WiFi.localIP().toString().c_str());
    mqtt.publish(T_STATUS, "online", true);
    mqtt.subscribe(T_GATE "/set", 1);
    publishState("boot");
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

  servoGarasi.setPeriodHertz(50);
  servoGarasi.attach(pinServo, 500, 2400);
  setPintu(false);

  // Tidak menunggu WiFi: perintah B/T harus tetap jalan walau jaringan mati.
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASS);

  net.setCACert(BROKER_CA);
  net.setConnectionTimeout(3000);  // ms
  net.setHandshakeTimeout(5);      // detik
  mqtt.setServer(MQTT_HOST, 8883);
  mqtt.setCallback(onMessage);
  mqtt.setBufferSize(512);

  Serial.println("Sistem Pintu Garasi Siap. Ketik B = buka, T = tutup");
}

// ================= LOOP =================
void loop() {
  connectMqtt();
  mqtt.loop();

  if (Serial.available()) {
    char perintah = toupper(Serial.read());
    if (perintah == 'B' || perintah == 'T') {
      setPintu(perintah == 'B');
      if (mqtt.connected()) publishState("manual");
    }
  }

  // Belum ada sensor slot: telemetri kosong hanya menjaga status tetap online di bridge.
  if (millis() - tTelemetry >= 5000) {
    tTelemetry = millis();
    if (mqtt.connected()) mqtt.publish(T_TELEMETRY, "{}");
  }
}
