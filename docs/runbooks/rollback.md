# Runbook: rollback

**Trigger:** release-failed card, `Degraded` Argo application, canary analysis failure, failed smoke test, or a
regression found after release.

## 1. Canary still in progress (most common)

Argo Rollouts aborts by itself when the Datadog analysis fails, and the stable version keeps serving. Confirm:

```bash
kubectl argo rollouts get rollout sample-api -n sample-api
```

If you need to stop a canary that is still progressing:

```bash
kubectl argo rollouts abort sample-api -n sample-api
```

## 2. Fully promoted release: roll back through Git (preferred)

Desired state lives in Git, so roll back in Git and let Argo CD converge. That keeps the audit trail and stops the
next sync from undoing the rollback.

```bash
git log --oneline -- helm/application/environments/prod.yaml     # find the last good digest commit
git revert <bad-commit>                                            # restores the previous signed digest
# open an MR/PR to main labelled "rollback": it uses the normal release approvals, which can be expedited
```

GitLab also has a manual `rollback-prod` job (`.gitlab/templates/rollback.yml`), which aborts the canary and runs
`argocd app rollback` per cloud. Afterwards, still revert in Git so the cluster does not drift back to the bad digest.

## 3. Infrastructure

Do **not** auto-revert Terraform changes that touch persistent data (databases, buckets, KMS). Assess impact,
then apply a reviewed forward-fix plan. Stateless resources can be reverted with a reviewed plan from the previous
commit.

## 4. Close out

- Post in the incident channel. The release-failed card links the pipeline.
- Comment on the Jira ticket. Open one if the cause was a defect.
- Add a regression test before re-releasing.
