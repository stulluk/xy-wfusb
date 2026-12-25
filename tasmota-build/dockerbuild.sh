#!/usr/bin/env bash
# Build Docker image for Tasmota XY-WFUSB custom firmware compilation.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

IMAGE="${TASMOTA_BUILD_IMAGE:-xy-wfusb-tasmota-builder:latest}"

docker build -t "$IMAGE" -f Dockerfile .

echo "Image ready: $IMAGE"

# Drop BuildKit build-cache records not used for 7 days (168h). Layers of
# existing images are kept. Set DOCKER_PRUNE_BUILD_CACHE=0 to skip.
if [ "${DOCKER_PRUNE_BUILD_CACHE:-1}" != 0 ]; then
  docker builder prune -f --filter until=168h >/dev/null || true
fi
