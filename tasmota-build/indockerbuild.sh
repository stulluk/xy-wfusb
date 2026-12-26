#!/usr/bin/env bash
# Build xy-wfusb custom Tasmota inside Docker (PlatformIO + Tasmota v15.4.0).
# Default: v1.6-test slim (tasmota-lite + ADS1115 override + WiFi-preserve patch).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

IMAGE="${TASMOTA_BUILD_IMAGE:-xy-wfusb-tasmota-builder:latest}"
TASMOTA_TAG="${TASMOTA_TAG:-v15.4.0}"
OUT_NAME="${TASMOTA_OUT_NAME:-xy-wfusb-custom-tasmota-v1.9.bin}"
# Use full `tasmota` env: FIRMWARE_LITE strips USE_I2C *after* override include.
PIO_ENV="${TASMOTA_PIO_ENV:-tasmota}"
TASMOTA_DIR="$SCRIPT_DIR/Tasmota"
OVERRIDE_SRC="$SCRIPT_DIR/user_config_override.h"
PATCH_WIFI="$SCRIPT_DIR/patches/xy-wfusb-preserve-wifi-on-cfgholder.patch"
OUTPUT_DIR="$SCRIPT_DIR/output"
FLASH_DIR="$SCRIPT_DIR/../flash"

mkdir -p "$OUTPUT_DIR" "$FLASH_DIR"

if [[ ! -f "$OVERRIDE_SRC" ]]; then
  echo "Missing $OVERRIDE_SRC" >&2
  exit 1
fi
if [[ ! -f "$PATCH_WIFI" ]]; then
  echo "Missing $PATCH_WIFI" >&2
  exit 1
fi

docker run --rm \
  -u "$(id -u):$(id -g)" \
  -e HOME=/work \
  -v "$SCRIPT_DIR:/work" \
  -w /work \
  "$IMAGE" \
  bash -lc '
set -euo pipefail
TAG="'"$TASMOTA_TAG"'"
PIO_ENV="'"$PIO_ENV"'"
if [[ ! -d Tasmota/.git ]]; then
  git clone --depth 1 --branch "$TAG" https://github.com/arendst/Tasmota.git Tasmota
fi
cd Tasmota
# Reset prior patches
git checkout -f HEAD -- tasmota/tasmota_support/settings.ino \
  tasmota/tasmota_support/support_tasmota.ino
cd /work
cp -f user_config_override.h Tasmota/tasmota/user_config_override.h
cd Tasmota
git apply /work/patches/xy-wfusb-preserve-wifi-on-cfgholder.patch
git apply /work/patches/xy-wfusb-ota-ok-only.patch
git apply /work/patches/xy-wfusb-link-led-follows-wifi.patch
pio run -e "$PIO_ENV"
'

FW="$TASMOTA_DIR/.pio/build/${PIO_ENV}/firmware.bin"
if [[ ! -f "$FW" ]]; then
  echo "Build failed: $FW not found" >&2
  exit 1
fi

cp -f "$FW" "$OUTPUT_DIR/$OUT_NAME"
cp -f "$FW" "$FLASH_DIR/$OUT_NAME"
gzip -9 -c -n "$FW" > "$OUTPUT_DIR/${OUT_NAME}.gz"
cp -f "$OUTPUT_DIR/${OUT_NAME}.gz" "$FLASH_DIR/${OUT_NAME}.gz"

ls -lh "$OUTPUT_DIR/$OUT_NAME" "$OUTPUT_DIR/${OUT_NAME}.gz" \
       "$FLASH_DIR/$OUT_NAME" "$FLASH_DIR/${OUT_NAME}.gz"
echo "SHA256: $(sha256sum "$OUTPUT_DIR/$OUT_NAME" | awk '{print $1}')"
echo "GZ SHA256: $(sha256sum "$OUTPUT_DIR/${OUT_NAME}.gz" | awk '{print $1}')"
