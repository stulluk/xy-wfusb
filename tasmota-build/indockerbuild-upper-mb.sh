#!/usr/bin/env bash
# Build the special XY-WFUSB image that runs from the second 1 MB of a 2 MB flash
# (for the one board whose first 1 MB is faulty). See upper-mb/README.md.
#
# Output (in output/ and ../flash/):
#   <name>-boot.bin  bootloader, written at 0x000000 (the only part in the first MB)
#   <name>-app.bin   application, written at 0x101000
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

IMAGE="${TASMOTA_BUILD_IMAGE:-xy-wfusb-tasmota-builder:latest}"
OUT_NAME="${TASMOTA_OUT_NAME:-xy-wfusb-custom-tasmota-v1.9-upper-mb}"
PIO_ENV="${TASMOTA_PIO_ENV:-tasmota}"
OUTPUT_DIR="$SCRIPT_DIR/output"
FLASH_DIR="$SCRIPT_DIR/../flash"
JOBS=$(( $(nproc) * 8 / 10 ))

mkdir -p "$OUTPUT_DIR" "$FLASH_DIR"

docker run --rm \
  --cpus "$JOBS" \
  -u "$(id -u):$(id -g)" \
  -e HOME=/work \
  -e PIO_ENV="$PIO_ENV" \
  -v "$SCRIPT_DIR:/work" \
  -w /work \
  "$IMAGE" \
  bash -lc '
set -euo pipefail
FW=/work/.platformio/packages/framework-arduinoespressif8266
TC=/work/.platformio/packages/toolchain-xtensa/bin
BUILD=/work/Tasmota/.pio/build-upper-mb

# 1. Bootloader that loads the application from 0x101000.
EB=/work/upper-mb/build/eboot
rm -rf "$EB" && mkdir -p "$EB"
cp "$FW"/bootloaders/eboot/*.c "$FW"/bootloaders/eboot/*.h "$FW"/bootloaders/eboot/*.ld \
   "$FW"/bootloaders/eboot/Makefile "$EB"/
patch -d "$EB" -p1 < /work/upper-mb/eboot-upper-mb.patch
make -C "$EB" XTENSA_TOOLCHAIN="$TC/" UZLIB_PATH="$FW/tools/sdk/uzlib/src" \
  INC="-I$FW/tools/sdk/include -I$FW/tools/sdk/uzlib/src" eboot.elf

# 2. Tasmota with the usual patches plus the upper-MB ones.
cd /work/Tasmota
cleanup() { rm -f /work/Tasmota/tasmota/xy_wfusb_upper_mb.cpp; }
trap cleanup EXIT
git checkout -f HEAD -- tasmota/tasmota_support/settings.ino \
  tasmota/tasmota_support/support_tasmota.ino
cp -f /work/user_config_override.h tasmota/user_config_override.h
git apply /work/patches/xy-wfusb-preserve-wifi-on-cfgholder.patch
git apply /work/patches/xy-wfusb-ota-ok-only.patch
git apply /work/patches/xy-wfusb-link-led-follows-wifi.patch
git apply /work/upper-mb/xy-wfusb-upper-mb-settings.patch
cp -f /work/upper-mb/xy_wfusb_upper_mb.cpp tasmota/
PLATFORMIO_BUILD_DIR="$BUILD" \
PLATFORMIO_BUILD_FLAGS="-DXY_WFUSB_UPPER_MB -Wl,--wrap=Cache_Read_Enable" \
  pio run -e "$PIO_ENV"

# 3. One image with our bootloader in front, as the normal build makes it.
python3 "$FW/tools/elf2bin.py" --eboot "$EB/eboot.elf" --app "$BUILD/$PIO_ENV/firmware.elf" \
  --flash_mode dout --flash_freq 40 --flash_size 1M --path "$TC" \
  --out /work/upper-mb/build/combined.bin
"$TC/xtensa-lx106-elf-nm" "$BUILD/$PIO_ENV/firmware.elf" | grep " T __wrap_Cache_Read_Enable" > /dev/null \
  || { echo "cache mapping wrapper is not linked" >&2; exit 1; }
'

COMBINED="$SCRIPT_DIR/upper-mb/build/combined.bin"
head -c 4096 "$COMBINED" > "$OUTPUT_DIR/$OUT_NAME-boot.bin"
tail -c +4097 "$COMBINED" > "$OUTPUT_DIR/$OUT_NAME-app.bin"
cp -f "$OUTPUT_DIR/$OUT_NAME-boot.bin" "$OUTPUT_DIR/$OUT_NAME-app.bin" "$FLASH_DIR/"

ls -l "$OUTPUT_DIR/$OUT_NAME-boot.bin" "$OUTPUT_DIR/$OUT_NAME-app.bin"
sha256sum "$OUTPUT_DIR/$OUT_NAME-boot.bin" "$OUTPUT_DIR/$OUT_NAME-app.bin"
