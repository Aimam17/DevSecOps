#!/usr/bin/env bash
# Build and push an image with BuildKit; print the pushed digest (the only identifier promoted afterwards).
#   build.sh <app-dir> <image-repo> [version]
set -euo pipefail
APP_DIR="$1"; REPO="$2"; VERSION="${3:-$(git rev-parse --short HEAD)}"
DOCKERFILE="${DOCKERFILE:-docker/applications/Dockerfile}"
docker buildx build \
  --file "$DOCKERFILE" \
  --build-arg APP_VERSION="$VERSION" \
  --label org.opencontainers.image.revision="$(git rev-parse HEAD)" \
  --provenance=mode=max --sbom=true \
  --tag "$REPO:$VERSION" \
  --metadata-file /tmp/build-metadata.json \
  --push "$APP_DIR"
DIGEST=$(python3 -c "import json;print(json.load(open('/tmp/build-metadata.json'))['containerimage.digest'])")
echo "$REPO@$DIGEST"
