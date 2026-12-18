#!/usr/bin/env bash
# argocd-wait.sh <app>...  Sync each Argo CD application in turn and wait for Synced/Healthy (Rollout
# analysis included). Apps are checked one after another, so a failure in the first cloud stops the bulk deploy.
# Uses a project-scoped, sync-only Argo CD token from Vault, never an admin token.
set -euo pipefail
[[ $# -ge 1 ]] || { echo "usage: argocd-wait.sh <app>..." >&2; exit 2; }
: "${ARGOCD_SERVER:?}" "${ARGOCD_AUTH_TOKEN:?}"
auth=(-H "Authorization: Bearer ${ARGOCD_AUTH_TOKEN}")
for app in "$@"; do
  api="https://${ARGOCD_SERVER}/api/v1/applications/${app}"
  curl -fsS -X POST "${auth[@]}" "${api}/sync" -d '{"prune":false}' >/dev/null || true
  ok=false
  for _ in $(seq 1 90); do
    s=$(curl -fsS "${auth[@]}" "$api" | jq -r '"\(.status.sync.status) \(.status.health.status)"')
    echo "$app: $s"
    case "$s" in
      "Synced Healthy") ok=true; break ;;
      *Degraded*) echo "$app degraded: rollout analysis failed or pods unhealthy" >&2; exit 1 ;;
    esac
    sleep 10
  done
  $ok || { echo "timed out waiting for $app" >&2; exit 1; }
done
