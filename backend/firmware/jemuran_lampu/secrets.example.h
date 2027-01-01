// Salin file ini menjadi secrets.h (di folder yang sama), lalu isi.
// secrets.h tidak ikut ter-commit: jangan menulis password di file .ino.
#pragma once

#define WIFI_SSID "nama-wifi"          // ESP32 hanya mendukung WiFi 2.4 GHz
#define WIFI_PASS "password-wifi"

#define HOUSE_ID "house1"              // harus sama dengan HOUSE_ID di backend/bridge/.env

#define MQTT_HOST "192.168.1.9"        // IP laptop yang menjalankan Mosquitto
#define MQTT_USER "esp32-laundry-light"
#define MQTT_PASS "password-dari-tim-backend"

// Isi backend/mosquitto/certs/ca.crt dari tim backend (BUKAN ca.key).
static const char BROKER_CA[] = R"EOF(
-----BEGIN CERTIFICATE-----
...
-----END CERTIFICATE-----
)EOF";
