# Runbook: Vault outage

**Principle: fail securely.** When Vault is down, pipelines stop instead of falling back to static credentials.
`vault-auth` fails the job and sends the `vault-unavailable` card. Running pods keep the secrets they already
rendered. New pods wait in `readyz` until Vault returns.

## Triage

```bash
vault status                                  # sealed? HA mode? leader?
kubectl -n vault get pods
kubectl -n vault logs vault-0 | tail -50
```

| Finding | Action |
|---|---|
| Sealed after restart | Auto-unseal should handle it. Check the cloud KMS key's IAM and availability |
| No leader / Raft quorum lost | Restore quorum: bring nodes back. With a majority permanently lost, run a Raft snapshot restore (below) |
| TLS errors | Certificate expired? Renew the `vault-tls` secret and restart pods one at a time |
| Auth errors only from CI | Not an outage. Check the JWT role's bound claims and the OIDC discovery URL |

## Restore from snapshot

```bash
vault operator raft snapshot restore -force /backups/vault-<date>.snap
```

Snapshots are taken hourly by `vault/kubernetes/backup/raft-snapshot-cronjob.yaml` and backed up off-cluster by Velero.

## While Vault is down

- Do not issue long-lived credentials or paste secrets into CI variables as a workaround.
- Pause deployments: the pipelines already fail closed.
- If emergency access is needed, use `docs/runbooks/emergency-access.md`.
