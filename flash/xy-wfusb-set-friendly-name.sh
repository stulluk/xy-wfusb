#!/usr/bin/env bash
# Set Tasmota web UI labels (FriendlyName1 + DeviceName) and verify via Status 0.
#
# Usage:
#   ./xy-wfusb-set-friendly-name.sh [HOST_OR_IP] [FRIENDLY_NAME]
#
# Defaults: HOST_OR_IP 192.168.1.169, FRIENDLY_NAME XY-WFUSB1
# Override defaults with env before calling: TASMOTA_HOST TASMOTA_FRIENDLY_NAME
#
# Requires: curl, python3 (verification JSON parse).
set -euo pipefail

HOST="${TASMOTA_HOST:-192.168.1.169}"
NAME="${TASMOTA_FRIENDLY_NAME:-XY-WFUSB1}"
if [[ "${#}" -ge 1 ]]; then
  HOST="$1"
fi
if [[ "${#}" -ge 2 ]]; then
  NAME="$2"
fi

BASE="http://${HOST}/cm"

if ! LC_ALL=C printf '%s' "${NAME}" | grep -qxE '^[[:alnum:][:space:]_.-]+$'; then
  echo "Friendly name must match [A-Za-z0-9 ._-]+ (no shells metachars)." >&2
  exit 1
fi

get() {
  local cmnd="$1"
  curl -sS --max-time 45 -G "$BASE" --data-urlencode "cmnd=${cmnd}"
}

echo "Target: ${BASE}"
echo "Setting FriendlyName1 and DeviceName to: ${NAME}"

get "Backlog FriendlyName1 ${NAME}; DeviceName ${NAME}"

echo
echo "Waiting for flash/NVS..."
sleep 2

RESP="$(get 'Status 0')"
if [[ -z "${RESP}" ]]; then
  echo "VERIFY FAIL: empty response from Status 0" >&2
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

friends = (d.get("Status") or {}).get("FriendlyName")

if isinstance(friends, list):
    if not friends or friends[0] != name:
        die("FriendlyName expected {!r} first element got {!r}".format(name, friends))
elif isinstance(friends, str):
    if friends != name:
        die("FriendlyName expected {!r} got {!r}".format(name, friends))
else:
    die("FriendlyName missing or strange: {!r}".format(friends))

dev = (d.get("Status") or {}).get("DeviceName") or ""

if dev != name:
    die("DeviceName expected {!r} got {!r}".format(name, dev))

print("VERIFY OK:")
print("  FriendlyName:", friends)
print("  DeviceName:  ", dev)
'

echo "(Refresh the web UI to see the label.)"
