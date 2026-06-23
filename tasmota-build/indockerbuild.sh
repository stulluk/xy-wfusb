#!/usr/bin/env bash
# Build xy-wfusb-custom-tasmota-v1.0.bin inside Docker (PlatformIO + Tasmota v15.4.0).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

IMAGE="${TASMOTA_BUILD_IMAGE:-xy-wfusb-tasmota-builder:latest}"
TASMOTA_TAG="${TASMOTA_TAG:-v15.4.0}"
OUT_NAME="${TASMOTA_OUT_NAME:-xy-wfusb-custom-tasmota-v1.4.bin}"
TASMOTA_DIR="$SCRIPT_DIR/Tasmota"
OVERRIDE_SRC="$SCRIPT_DIR/user_config_override.h"
OUTPUT_DIR="$SCRIPT_DIR/output"
FLASH_DIR="$SCRIPT_DIR/../flash"

mkdir -p "$OUTPUT_DIR"

if [[ ! -f "$OVERRIDE_SRC" ]]; then
  echo "Missing $OVERRIDE_SRC" >&2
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
if [[ ! -d Tasmota/.git ]]; then
  git clone --depth 1 --branch "$TAG" https://github.com/arendst/Tasmota.git Tasmota
fi
cp -f user_config_override.h Tasmota/tasmota/user_config_override.h
cd Tasmota
pio run -e tasmota
'

FW="$TASMOTA_DIR/.pio/build/tasmota/firmware.bin"
if [[ ! -f "$FW" ]]; then
  echo "Build failed: $FW not found" >&2
  exit 1
fi

cp -f "$FW" "$OUTPUT_DIR/$OUT_NAME"
cp -f "$FW" "$FLASH_DIR/$OUT_NAME"

ls -lh "$OUTPUT_DIR/$OUT_NAME" "$FLASH_DIR/$OUT_NAME"
echo "SHA256: $(sha256sum "$OUTPUT_DIR/$OUT_NAME" | awk "{print \$1}")"
