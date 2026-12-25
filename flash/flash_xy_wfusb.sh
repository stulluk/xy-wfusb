#!/usr/bin/env bash
# Flash Tasmota on Sinilink XY-WFUSB (ESP8266).
# Prerequisites: GPIO0 -> GND at reset/power-on, stable 3.3V, TX/RX crossed to USB-UART,
# common GND. Default parameters match common 1 MB ESP8266 + Tasmota docs.
#
# Usage:
#   ./setup_env.sh
#   ./download_tasmota.sh
#   ./flash_xy_wfusb.sh [serial_port]
#
# Examples:
#   ./flash_xy_wfusb.sh /dev/serial-ws6
#   ERASE_BEFORE=1 ./flash_xy_wfusb.sh /dev/serial-ws6
#
# Optional environment:
#   ERASE_BEFORE=1     Run erase_flash before write (recommended on very dirty flash)
#   FLASH_MODE=dout    dout|dio (default dout, Tasmota ESP8266 default in docs)
#   FLASH_FREQ=40m     40m|26m|20m (default 40m)
#   CHIP=esp8266       (default esp8266)
#   ESPTOOL_BEFORE=default_reset|no_reset   (default default_reset)
#   ESPTOOL_AFTER=hard_reset|no_reset       (default hard_reset)
#   CONNECT_ATTEMPTS=N   (default unset; esptool default ~7)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

PORT="${1:-/dev/serial-ws6}"
STOCK_BIN="${SCRIPT_DIR}/tasmota.bin"
if [[ -z "${BIN:-}" ]]; then
  if [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.7.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.7.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.6-test.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.6-test.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.5.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.5.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.4.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.4.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.3.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.3.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.2.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.2.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.1.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.1.bin"
  elif [[ -f "${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.0.bin" ]]; then
    BIN="${SCRIPT_DIR}/xy-wfusb-custom-tasmota-v1.0.bin"
  else
    BIN="$STOCK_BIN"
  fi
fi
CHIP="${CHIP:-esp8266}"
FLASH_SIZE="${FLASH_SIZE:-1MB}"
FLASH_MODE="${FLASH_MODE:-dout}"
FLASH_FREQ="${FLASH_FREQ:-40m}"
ESPTOOL_BEFORE="${ESPTOOL_BEFORE:-default_reset}"
ESPTOOL_AFTER="${ESPTOOL_AFTER:-hard_reset}"

if [[ ! -f .venv/bin/activate ]]; then
  echo "Missing venv. Run: ${SCRIPT_DIR}/setup_env.sh" >&2
  exit 1
fi

if [[ ! -f "$BIN" ]]; then
  echo "Missing firmware: $BIN" >&2
  echo "  Custom: build ../tasmota-build/indockerbuild.sh" >&2
  echo "  Stock:  run ${SCRIPT_DIR}/download_tasmota.sh" >&2
  exit 1
fi

# shellcheck source=/dev/null
source .venv/bin/activate

echo "Serial:    $PORT"
echo "Firmware:  $BIN"
echo "Chip:      $CHIP"
echo "Flash sz:  $FLASH_SIZE mode=$FLASH_MODE freq=$FLASH_FREQ"
echo "esptool:   --before $ESPTOOL_BEFORE --after $ESPTOOL_AFTER${CONNECT_ATTEMPTS:+ --connect-attempts $CONNECT_ATTEMPTS}"
echo ""

if [[ "${ERASE_BEFORE:-0}" == "1" ]]; then
  echo "Erasing flash..."
  # shellcheck disable=SC2086
  python -m esptool --chip "$CHIP" --port "$PORT" \
    --before "$ESPTOOL_BEFORE" --after "$ESPTOOL_AFTER" \
    ${CONNECT_ATTEMPTS:+--connect-attempts "${CONNECT_ATTEMPTS}"} \
    erase_flash
  echo ""
fi

echo "Writing Tasmota at 0x0 ..."
# shellcheck disable=SC2086
python -m esptool --chip "$CHIP" --port "$PORT" \
  --before "$ESPTOOL_BEFORE" --after "$ESPTOOL_AFTER" \
  ${CONNECT_ATTEMPTS:+--connect-attempts "${CONNECT_ATTEMPTS}"} \
  write_flash \
  --flash_size "$FLASH_SIZE" \
  --flash_mode "$FLASH_MODE" \
  --flash_freq "$FLASH_FREQ" \
  0x0 "$BIN"

echo ""
echo "Done. Disconnect GPIO0 from GND, then power-cycle the module."
