#!/usr/bin/env bash
# notify.sh <card> key=value ...   Sends a Teams card (credentials from Vault); prints it when unconfigured.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=/dev/null
source "$here/load-integration-secrets.sh" || true
PYTHONPATH="$here/.." python3 -m pipeline_kit notify "$@"
