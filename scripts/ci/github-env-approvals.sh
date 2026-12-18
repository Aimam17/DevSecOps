#!/usr/bin/env bash
# github-env-approvals.sh <environment> <min-distinct-approvers>
# Fails closed: an environment without required reviewers lets a job through with no human decision, so the
# approval job also checks that real people approved this run's deployment to <environment>, that there are
# enough distinct approvers, and that the person who triggered the run is not one of them.
# Needs `actions: read` and GH_TOKEN.
set -euo pipefail
env_name="${1:?environment}"; min="${2:-1}"
approvals=$(gh api "repos/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}/approvals" \
  --jq "[.[] | select(.state == \"approved\") | select(any(.environments[]; .name == \"${env_name}\")) | .user.login] | unique")
count=$(jq --arg actor "${GITHUB_ACTOR}" '[.[] | select(. != $actor)] | length' <<<"$approvals")
echo "approvers for ${env_name}: ${approvals} (triggered by ${GITHUB_ACTOR})"
if (( count < min )); then
  echo "::error::${env_name} needs ${min} independent approver(s); found ${count}. Configure required reviewers on the" \
       "'${env_name}' environment (governance/github/environments.tf). Without them this gate fails closed."
  exit 1
fi
