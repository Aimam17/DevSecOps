#!/usr/bin/env bash
# promote.sh <stage> [pipeline_kit promote args...]
# Runs the diagram decision, sends the alerts it names, and maps "await approval" (exit 2) to a clear
# message. Exit: 0 proceed, 1 blocked, 2 waiting for approval.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
stage="${1:?stage}"; shift
mkdir -p reports
PYTHONPATH="$here/.." python3 -m pipeline_kit promote --stage "$stage" --out reports/promotion.json "$@"
rc=$?
for card in $(jq -r '.alerts[]?' reports/promotion.json 2>/dev/null); do
  summary=$(jq -r '.edge' reports/promotion.json)
  "$here/notify.sh" "$card" "summary=$summary" "branch=${CI_COMMIT_BRANCH:-${GITHUB_REF_NAME:-}}" \
    "pipeline_url=${CI_PIPELINE_URL:-${GITHUB_SERVER_URL:-}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}}" \
    "project=${CI_PROJECT_PATH:-${GITHUB_REPOSITORY:-}}" || echo "notification failed (non-blocking)"
done
if [[ $rc -eq 2 ]]; then
  echo "Waiting for approval: $(jq -r '.approvals_required | join(", ")' reports/promotion.json)"
fi
exit $rc
