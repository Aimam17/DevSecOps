#!/usr/bin/env bash
# Rotate a static KV secret with check-and-set, then trigger consumers to pick it up.
# Dynamic secrets (cloud creds, database) rotate on lease expiry and need no action here.
# Usage: rotate-secrets.sh <kv-path> <key> [--generate]   e.g. rotate-secrets.sh apps/sample-api/app payments_api_key --generate
set -euo pipefail
path="${1:?kv path under kv/}"; key="${2:?key}"; mode="${3:-}"
: "${VAULT_ADDR:?}" "${VAULT_TOKEN:?}"

current=$(vault kv metadata get -format=json "kv/${path}" | jq -r .data.current_version)
if [[ "$mode" == "--generate" ]]; then
  value=$(openssl rand -base64 48 | tr -d '\n')
else
  read -r -s -p "New value for ${key}: " value; echo
fi
# -cas makes the write fail if someone else rotated in the meantime.
printf '%s' "$value" | vault kv patch -cas="$current" "kv/${path}" "${key}=-" >/dev/null
unset value
echo "Rotated kv/${path}#${key} (was version ${current})."
echo "VaultStaticSecret consumers restart automatically; agent-injected pods re-render within the template refresh."
