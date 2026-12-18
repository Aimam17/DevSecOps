# Runbook: emergency (break-glass) access

Use this only when the normal path (MR/PR → pipeline → approvals) cannot restore service in time.

1. The incident commander declares break-glass in the incident channel, with the reason.
2. Two people from `emergency-approver` + `security` retrieve the response-wrapped AppRole secret ID:
   ```bash
   vault unwrap <wrapping-token>          # single use; the wrapping token was created by security
   vault write auth/approle-breakglass/login role_id=... secret_id=...
   ```
   Tokens last 15 minutes (`max 1h`) and every request is in the Vault audit log.
3. Make the smallest possible change. Prefer the `hotfix/*` pipeline with `emergency-approval`, which still scans,
   over manual cluster access.
4. Within 24 hours: open a Jira ticket, back-merge any hotfix, rotate the break-glass secret ID, and review the audit
   log with security.

Bypassing branch protection or rulesets is restricted to this procedure. Every bypass is visible in the
platform audit log.
