#!/usr/bin/env bash
# Source me. Reads the Teams webhook and Jira credentials from Vault into this job's environment only.
# Shared by GitLab and GitHub jobs; requires VAULT_ADDR and VAULT_TOKEN (vault/scripts/authenticate.sh).
if [[ -z "${VAULT_TOKEN:-}" ]]; then
  echo "load-integration-secrets: no VAULT_TOKEN; notifications will be printed, not sent" >&2
  return 0 2>/dev/null || exit 0
fi
_n=$(curl -fsS -H "X-Vault-Token: ${VAULT_TOKEN}" "${VAULT_ADDR}/v1/kv/data/shared/notifications" | jq -c .data.data) || {
  echo "Vault unavailable: cannot load notification credentials" >&2; return 1 2>/dev/null || exit 1; }
export TEAMS_WEBHOOK_URL JIRA_URL JIRA_USER JIRA_TOKEN
TEAMS_WEBHOOK_URL=$(jq -r '.teams_webhook_url // empty' <<<"$_n")
JIRA_URL=$(jq -r '.jira_url // empty' <<<"$_n")
JIRA_USER=$(jq -r '.jira_user // empty' <<<"$_n")
JIRA_TOKEN=$(jq -r '.jira_token // empty' <<<"$_n")
if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
  for v in "$TEAMS_WEBHOOK_URL" "$JIRA_TOKEN"; do
    if [[ -n "$v" ]]; then echo "::add-mask::$v"; fi
  done
fi
unset _n
