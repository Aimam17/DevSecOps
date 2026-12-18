#!/usr/bin/env bash
# SBOM for an image digest with Syft, in SPDX and CycloneDX.
#   generate-sbom.sh <image@digest> [out-dir]
set -euo pipefail
IMAGE="$1"; OUT="${2:-reports}"; mkdir -p "$OUT"
syft "$IMAGE" -o "spdx-json=$OUT/sbom.spdx.json" -o "cyclonedx-json=$OUT/sbom.cdx.json"
echo "SBOMs in $OUT/"
