#!/usr/bin/env bash
# Download Tasmota release binary for ESP8266 (standard "tasmota" build).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

OUT="${1:-tasmota.bin}"
URL="${TASMOTA_BIN_URL:-https://ota.tasmota.com/tasmota/release/tasmota.bin}"

echo "Downloading: $URL"
echo "Output:      $OUT"
curl -fL --retry 3 --retry-delay 2 -o "$OUT" "$URL"
ls -lh "$OUT"
echo "SHA256: $(sha256sum "$OUT" | awk '{print $1}')"
