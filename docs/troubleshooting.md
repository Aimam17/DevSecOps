# Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `branch 'x' does not match the naming policy` | Branch name lacks type/Jira key | Rename: `git branch -m feature/PROJ-123-short-desc` |
| `commit message does not follow the policy` | Not Conventional Commits, or `feat`/`fix`/`sec` without a Jira key | `git commit --amend` / interactive rebase locally, then force-push your **own** feature branch |
| Gate `BLOCKED` on predev/dev with an old CVE | Baseline missing (first run, or target-branch artifact expired) | Re-run the target branch pipeline to refresh `record-baseline`, or remediate |
| Gate blocks a finding you accept | Needs an exception | Add to `governance/policies/vulnerability-exceptions.yaml` (≤ 90 days, two approvers) and run `validate-exceptions` |
| `exposed credential ... not approvable` | Secret detected | Follow `docs/runbooks/secret-leak.md`. Secrets can't be excepted. If it's a test fixture, place it under `security/test-fixtures/` |
| `promote` exit 2 / job shows "waiting for approval" | Gate found new criticals | Approver from the named role approves the MR or environment. Approvals on older commits don't count |
| `Vault unavailable: failing securely` | `VAULT_ADDR` unreachable or role/claim mismatch | Check `vault read auth/jwt-github/role/github-<env>` bound claims (repository, environment). See `docs/runbooks/vault-outage.md` |
| Helm: `image.digest is required` | Deploy without a pinned digest | Expected guard. Deploy through the pipeline, which sets the digest |
| Kyverno: `image signature verification failed` | Image not signed by this repository's workflows | Build through `reusable-docker.yml`/`.docker-build`. Don't deploy hand-built images |
| Argo app `Degraded` after deploy | Canary analysis failed (Datadog error rate) or probes failing | `kubectl argo rollouts get rollout sample-api -n sample-api`. Rollback in `docs/runbooks/rollback.md` |
| `terraform init` fails with backend errors in CI validate | Backend block needs credentials | CI uses `init -backend=false`. For plans, check the OIDC role and state bucket from `bootstrap` |
| Teams cards printed, not sent | No webhook in Vault (dry run) | `vault kv put kv/shared/notifications teams_webhook_url=...` |
| Jira tickets duplicated | Fingerprint changed (file moved / different component) | Expected for different locations. Close the duplicate, and the label `fp-…` links each ticket to its finding |
