#!/usr/bin/env bash
# Build Docker image for Tasmota XY-WFUSB custom firmware compilation.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

IMAGE="${TASMOTA_BUILD_IMAGE:-xy-wfusb-tasmota-builder:latest}"

docker build -t "$IMAGE" -f Dockerfile .

echo "Image ready: $IMAGE"
