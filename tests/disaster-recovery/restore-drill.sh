#!/usr/bin/env bash
# Quarterly DR drill (docs/runbooks/disaster-recovery.md): restore the latest Velero backup of a namespace
# into a scratch namespace, prove the app comes up healthy, record the measured RTO, then clean up.
# Usage: restore-drill.sh <namespace> [kube-context]
set -euo pipefail
ns="${1:?namespace}"; ctx="${2:-$(kubectl config current-context)}"
drill="${ns}-drill-$(date +%Y%m%d%H%M)"
start=$(date +%s)

backup=$(velero --kubecontext "$ctx" backup get -o json \
  | jq -r --arg ns "$ns" '[.items[] | select(.status.phase=="Completed") | select(.spec.includedNamespaces | index($ns))]
                           | sort_by(.status.completionTimestamp) | last | .metadata.name')
[[ -n "$backup" && "$backup" != "null" ]] || { echo "no completed backup for $ns" >&2; exit 1; }
echo "Restoring $backup -> $drill"

velero --kubecontext "$ctx" restore create "$drill" --from-backup "$backup" \
  --namespace-mappings "${ns}:${drill}" --wait
kubectl --context "$ctx" -n "$drill" rollout status deploy --timeout=10m

pod=$(kubectl --context "$ctx" -n "$drill" get pod -l app.kubernetes.io/name="$ns" -o jsonpath='{.items[0].metadata.name}')
kubectl --context "$ctx" -n "$drill" exec "$pod" -- python -c \
  "import urllib.request;assert urllib.request.urlopen('http://127.0.0.1:8080/healthz').status==200"

rto=$(( $(date +%s) - start ))
echo "DR drill passed: backup=${backup} restored_namespace=${drill} measured_rto_seconds=${rto}"
kubectl --context "$ctx" delete namespace "$drill" --wait=false
