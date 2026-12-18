#!/usr/bin/env bash
# Sign the registry digest with Cosign and attach the SBOM as a signed attestation.
# Keyless (OIDC identity of the CI job) by default; set COSIGN_KEY (e.g. a Vault Transit/KMS URI) for key-based.
#   sign-image.sh <image@digest> [sbom.spdx.json]
set -euo pipefail
IMAGE="$1"; SBOM="${2:-reports/sbom.spdx.json}"
[[ "$IMAGE" == *@sha256:* ]] || { echo "sign a digest, not a tag: $IMAGE" >&2; exit 1; }
KEY_ARGS=(); [[ -n "${COSIGN_KEY:-}" ]] && KEY_ARGS=(--key "$COSIGN_KEY")
cosign sign --yes "${KEY_ARGS[@]}" "$IMAGE"
[[ -f "$SBOM" ]] && cosign attest --yes "${KEY_ARGS[@]}" --type spdxjson --predicate "$SBOM" "$IMAGE"
echo "signed $IMAGE"
