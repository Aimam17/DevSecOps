#!/usr/bin/env bash
# Exchange the CI platform's OIDC token for a short-lived Vault token and print VAULT_TOKEN to stdout.
#   GitHub:  needs `permissions: id-token: write`; uses ACTIONS_ID_TOKEN_REQUEST_URL/TOKEN.
#   GitLab:  needs `id_tokens: VAULT_ID_TOKEN: {aud: ...}` in the job.
# Usage: VAULT_ADDR=https://vault.example.com authenticate.sh <environment>
set -euo pipefail
env_name="${1:?environment (dev|qa|prod)}"
: "${VAULT_ADDR:?VAULT_ADDR must be set}"

if [[ -n "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ]]; then
  owner="${GITHUB_REPOSITORY%%/*}"
  jwt=$(curl -fsS -H "Authorization: bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
    "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=https://github.com/${owner}" | jq -r .value)
  mount="jwt-github"; role="github-${env_name}"
elif [[ -n "${VAULT_ID_TOKEN:-}" ]]; then
  jwt="${VAULT_ID_TOKEN}"; mount="jwt-gitlab"; role="gitlab-${env_name}"
else
  echo "No CI OIDC token available (not running in GitHub Actions or GitLab CI)" >&2
  exit 1
fi

token=$(curl -fsS --retry 3 --retry-delay 2 -X POST "${VAULT_ADDR}/v1/auth/${mount}/login" \
  -H 'Content-Type: application/json' \
  -d "$(jq -n --arg role "$role" --arg jwt "$jwt" '{role:$role, jwt:$jwt}')" | jq -r .auth.client_token)

if [[ -z "$token" || "$token" == "null" ]]; then
  echo "Vault login failed for role ${role}" >&2
  exit 1
fi
echo "$token"
