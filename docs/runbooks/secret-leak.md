# Runbook: leaked secret

**Trigger:** Gitleaks finding, GitHub/GitLab push protection, Falco or Datadog alert, or a report.

Speed matters more than cleanup: assume the secret has already been copied.

1. **Revoke and rotate now.** Do this before touching Git.
   - Vault-managed: `vault/scripts/rotate-secrets.sh <path> <key> --generate`, or revoke the lease
     (`vault lease revoke -prefix <path>`).
   - Cloud keys: deactivate the key in IAM, then delete it. Static keys should not exist here.
   - Teams webhook: delete and recreate the workflow trigger, then update `kv/shared/notifications`.
   - Jira, Datadog and GitHub tokens: revoke in the provider console.
2. **Assess use.** Check CloudTrail, Azure activity logs, GCP audit logs, the Vault audit log and provider access logs
   for activity since the commit time.
3. **Remove from the code.** Replace the value with a Vault reference and merge the fix. History rewriting is optional
   and coordinated, because the secret is already rotated.
4. **Record it.** Open a Jira security incident with the timeline. The gate keeps blocking until the finding is gone.

Exposed credentials are **not eligible** for vulnerability exceptions. No approval can push them through a gate,
by design and enforced in `pipeline_kit`.
