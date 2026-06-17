#!/usr/bin/env bash
# Apply Sinilink XY-WFUSB GPIO map + template over Tasmota HTTP /cm API.
#
# Fixes "Generic" UI with no On/Off: stored Template JSON must match live GPIO roles.
#
# Usage:
#   ./apply_xy_wfusb_tasmota_api.sh [host_or_ip]
# Example:
#   ./apply_xy_wfusb_tasmota_api.sh 192.168.1.169
#
# Requires: curl. No web auth unless you uncomment -u USER:PASS patterns.
#
# Blakadder: https://templates.blakadder.com/sinilink_XY-WFUSB.html
#
# LED note: Stock Blakadder uses Led_i on GPIO14 (LED on when relay OFF). Many people
# prefer Led (non-inverted) so green stays on with Power ON—we use Led1 (288) on GPIO14.
set -euo pipefail

HOST="${1:-192.168.1.169}"
BASE="http://${HOST}/cm"
TPL='{"NAME":"XY-WFUSB","GPIO":[1,1,0,1,32,224,0,0,0,0,288,0,544,0],"FLAG":0,"BASE":18}'

get() {
  local cmnd="$1"
  curl -sS --max-time 90 -G "$BASE" --data-urlencode "cmnd=${cmnd}"
}

echo "Target: ${BASE}"
echo "1) Generic module + template JSON (NV store)..."
get "Backlog Module 18; Template ${TPL}"
echo

echo "2) GPIO roles (runtime): Button1@4, Relay1@5, Led1@14, LedLink@16..."
get "Backlog GPIO4 32; GPIO5 224; GPIO14 288; GPIO16 544; Restart 1"
echo "(device rebooting...)"

sleep 28
echo
echo "3) Verify..."
echo "--- Template ---"
get "Template"
echo
echo "--- Module ---"
get "Module"
echo
echo "--- Gpio ---"
get "Gpio"
echo
echo "--- Power ---"
get "Power1"
echo
