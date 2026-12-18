#!/usr/bin/env bash
# Scan an image by digest with Trivy; write JSON + SARIF for the gate and code-scanning upload.
#   scan.sh <image@digest> [out-dir]
set -euo pipefail
IMAGE="$1"; OUT="${2:-reports}"; mkdir -p "$OUT"
trivy image --quiet --scanners vuln,secret --ignore-unfixed=false --format json --output "$OUT/trivy-image.json" "$IMAGE"
trivy convert --format sarif --output "$OUT/trivy-image.sarif" "$OUT/trivy-image.json"
echo "trivy results in $OUT/"
