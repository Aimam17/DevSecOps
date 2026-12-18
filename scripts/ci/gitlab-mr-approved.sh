#!/usr/bin/env bash
# Prints true / false / pending: whether the merge request satisfies its approval rules, including rules that
# the scan result policy (.gitlab/policies/security-policy.yml) adds when new critical findings exist.
# This is how GitLab feeds the diagram's "Dev-Lead Approval" and "Leadership + Security Approvals" decisions.
set -euo pipefail
iid="${CI_MERGE_REQUEST_IID:-}"
[[ -z "$iid" ]] && { echo pending; exit 0; }
r=$(curl -fsS -H "PRIVATE-TOKEN: ${GITLAB_API_TOKEN:?}" "${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/merge_requests/${iid}/approvals")
if [[ "$(jq -r .approved <<<"$r")" == "true" ]]; then echo true
elif [[ "$(jq -r '.rejected_by // [] | length' <<<"$r")" != "0" ]]; then echo false
else echo pending; fi
