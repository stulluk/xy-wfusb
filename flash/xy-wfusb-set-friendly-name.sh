#!/usr/bin/env bash
# Set the per-unit identity and verify it via Status 0.
#
# Writes FriendlyName1, DeviceName, and Hostname to the same label
# (for example wfusb1). Hostname makes the plug reboot and announce that
# name on DHCP. This custom build sets MQTT_USE false, so the Topic
# command does not exist; Status.Topic stays the compiled MAC suffix.
#
# Pi-hole static dhcp-host names are separate. Set those to the same label
# or the scanner shows the static name instead of the plug hostname.
#
# Usage:
#   ./xy-wfusb-set-friendly-name.sh [HOST_OR_IP] [NAME]
#
# Defaults: HOST_OR_IP 192.168.1.171, NAME wfusb1
# Override defaults with env before calling: TASMOTA_HOST TASMOTA_FRIENDLY_NAME
#
# Requires: curl, python3 (verification JSON parse).
set -euo pipefail

HOST="${TASMOTA_HOST:-192.168.1.171}"
NAME="${TASMOTA_FRIENDLY_NAME:-wfusb1}"
if [[ "${#}" -ge 1 ]]; then
  HOST="$1"
fi
if [[ "${#}" -ge 2 ]]; then
  NAME="$2"
fi

BASE="http://${HOST}/cm"

# Hostname and DNS label: letters, digits, hyphen, 1..32, no leading/trailing hyphen.
if ! LC_ALL=C printf '%s' "${NAME}" | grep -qxE '^[A-Za-z0-9]([A-Za-z0-9-]{0,30}[A-Za-z0-9])?$'; then
  echo "Name must be a hostname label: [A-Za-z0-9-], 1-32 chars, no leading or trailing hyphen." >&2
  exit 1
fi

get() {
  local cmnd="$1"
  curl -sS --max-time 15 -G "$BASE" --data-urlencode "cmnd=${cmnd}"
}

echo "Target: ${BASE}"
echo "Setting FriendlyName1, DeviceName, and Hostname to: ${NAME}"
echo "Topic is not set: this firmware builds with MQTT off."

get "Backlog FriendlyName1 ${NAME}; DeviceName ${NAME}"
echo

# Hostname restarts the plug. The HTTP call often dies mid-response.
echo "Setting Hostname (device will reboot)..."
curl -sS --max-time 8 -G "$BASE" --data-urlencode "cmnd=Hostname ${NAME}" || true
echo

echo "Waiting for reboot..."
RESP=""
for _ in $(seq 1 25); do
  sleep 2
  if RESP="$(get 'Status 0' 2>/dev/null)" && [[ -n "${RESP}" ]]; then
    break
  fi
  RESP=""
done

if [[ -z "${RESP}" ]]; then
  echo "VERIFY FAIL: no Status 0 after reboot" >&2
  exit 2
fi

export __TASMOTA_FN_VERIFY_NAME="${NAME}"

echo "${RESP}" | python3 -c '
import json
import os
import sys


def die(msg):
    print("VERIFY FAIL:", msg, file=sys.stderr)
    sys.exit(4)


name = os.environ["__TASMOTA_FN_VERIFY_NAME"]
try:
    d = json.load(sys.stdin)
except json.JSONDecodeError as e:
    print("VERIFY FAIL: invalid JSON from Status 0:", e, file=sys.stderr)
    sys.exit(3)

status = d.get("Status") or {}
friends = status.get("FriendlyName")

if isinstance(friends, list):
    if not friends or friends[0] != name:
        die("FriendlyName expected {!r} first element got {!r}".format(name, friends))
elif isinstance(friends, str):
    if friends != name:
        die("FriendlyName expected {!r} got {!r}".format(name, friends))
else:
    die("FriendlyName missing or strange: {!r}".format(friends))

dev = status.get("DeviceName") or ""
if dev != name:
    die("DeviceName expected {!r} got {!r}".format(name, dev))

host = (d.get("StatusNET") or {}).get("Hostname") or ""
if host != name:
    die("Hostname expected {!r} got {!r}".format(name, host))

print("VERIFY OK:")
print("  FriendlyName:", friends)
print("  DeviceName:  ", dev)
print("  Hostname:    ", host)
print("  Topic:       ", status.get("Topic"), "(unchanged; MQTT is off)")
'

echo "(Refresh the web UI to see the label.)"
