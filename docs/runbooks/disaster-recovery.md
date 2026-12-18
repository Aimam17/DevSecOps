# Runbook: disaster recovery

| Scenario | Target | Mechanism |
|---|---|---|
| Namespace / workload loss | RTO 30 min, RPO 24 h (illustrative, not measured) | Velero daily backups (`kubernetes/backup/velero-schedule.yaml`) |
| Cluster loss | RTO 2 h | Terraform re-create + Argo CD re-sync from Git + Velero restore of stateful namespaces |
| Region loss | Per business decision | Serve from another cloud: the same signed digest is already deployed to AWS, Azure and GCP |
| Vault loss | see `vault-outage.md` | Raft snapshots + KMS auto-unseal |

## Restore a namespace

```bash
velero backup get
velero restore create --from-backup <backup> --include-namespaces sample-api
kubectl -n sample-api rollout status deploy/sample-api
```

## Re-create a cluster

1. `terraform -chdir=terraform/environments/<cloud>/<env> apply` (reviewed plan).
2. Bootstrap platform services: Argo CD, then `argocd/applications/root.yaml` (app of apps). This brings back Kyverno,
   Rollouts, the Vault Secrets Operator, Velero, Falco and Datadog.
3. Restore stateful namespaces with Velero.
4. Re-point DNS and health checks, and confirm the Datadog synthetics are green.

## Drill (quarterly)

`tests/disaster-recovery/restore-drill.sh sample-api` restores into a scratch namespace, checks health, prints the
**measured** RTO and cleans up. Record the result in the DR log. In QA, Chaos Mesh experiments
(`tests/disaster-recovery/chaos/`) check that PDB, HPA and readiness hold up under pod loss and latency.
