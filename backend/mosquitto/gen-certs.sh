#!/usr/bin/env bash
# Membuat sertifikat TLS untuk listener 8883 Mosquitto.
#   bash gen-certs.sh <IP laptop di WiFi> [IP lain ...]
# CA dibuat sekali saja (certs/ca.crt inilah yang ditanam di firmware ESP32).
# Sertifikat server dibuat ulang setiap kali dijalankan: jalankan lagi bila IP
# laptop berubah, ESP32 tidak perlu di-flash ulang karena CA-nya tetap.
set -euo pipefail
cd "$(dirname "$0")"
[ $# -ge 1 ] || { echo "Pakai: bash gen-certs.sh <IP laptop> [IP lain ...]"; exit 1; }
export MSYS_NO_PATHCONV=1  # Git Bash: jangan ubah "/CN=..." jadi path Windows
mkdir -p certs

if [ ! -f certs/ca.key ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout certs/ca.key -out certs/ca.crt -subj "/CN=Smart House Kelompok 4 CA"
  echo "CA baru: certs/ca.crt (bagikan ke tim hardware), certs/ca.key (RAHASIA, jangan dibagikan)"
fi

san="DNS:localhost,IP:127.0.0.1"
for ip in "$@"; do san="$san,IP:$ip"; done

# File biasa, bukan <(...): openssl di Windows tidak bisa membuka /dev/fd.
printf 'subjectAltName=%s\nextendedKeyUsage=serverAuth\n' "$san" > certs/server.ext
openssl req -newkey rsa:2048 -nodes -keyout certs/server.key -out certs/server.csr \
  -subj "/CN=smarthouse-broker"
openssl x509 -req -in certs/server.csr -CA certs/ca.crt -CAkey certs/ca.key -CAcreateserial \
  -days 825 -sha256 -out certs/server.crt -extfile certs/server.ext
rm certs/server.csr certs/server.ext
echo "Sertifikat server untuk: $san"
