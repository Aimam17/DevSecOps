#!/usr/bin/env bash
# Verify signature + SBOM attestation before deployment (Kyverno enforces the same in-cluster).
#   verify-image.sh <image@digest>
set -euo pipefail
IMAGE="$1"
IDENTITY="${COSIGN_IDENTITY_REGEXP:-^https://github.com/Aimam17/DevSecOps/.github/workflows/.+@refs/heads/(main|qa|dev|predev)$}"
ISSUER="${COSIGN_ISSUER:-https://token.actions.githubusercontent.com}"
cosign verify --certificate-identity-regexp "$IDENTITY" --certificate-oidc-issuer "$ISSUER" "$IMAGE" >/dev/null
cosign verify-attestation --type spdxjson --certificate-identity-regexp "$IDENTITY" --certificate-oidc-issuer "$ISSUER" "$IMAGE" >/dev/null
echo "verified $IMAGE"
