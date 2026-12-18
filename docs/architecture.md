# Architecture

```mermaid
flowchart TB
    dev[Developer] -->|branch + MR/PR| git[(GitLab / GitHub)]
    git --> ci[Centralized pipeline<br/>.gitlab-ci.yml · .github/workflows]
    subgraph pipeline[Same logic on both platforms: scripts/pipeline_kit]
      v[Validate<br/>branch, commits, lint] --> t[Test<br/>pytest, policy tests]
      t --> s[Scan<br/>Gitleaks, Semgrep, Trivy, Checkov]
      s --> b[Build<br/>rootless BuildKit]
      b --> sg[SBOM + sign<br/>Syft, Cosign keyless]
      sg --> g{Policy gate<br/>gate + promote}
    end
    ci --> pipeline
    ci -.OIDC.-> vault[(HashiCorp Vault)]
    vault -.short-lived creds.-> clouds
    g -->|digest pinned in Git| argo[Argo CD + Argo Rollouts]
    g -->|plan / approved apply| tf[Terraform] --> clouds
    ans[Ansible<br/>runners, VMs] --> clouds
    argo --> clouds
    subgraph clouds[AWS · Azure · GCP]
      eks[EKS] --- aks[AKS] --- gke[GKE]
    end
    kyv[Kyverno: signed images only,<br/>Pod Security restricted] --- clouds
    clouds --> dd[Datadog<br/>APM, logs, monitors, SLOs]
    g -->|alerts| teams[Microsoft Teams]
    g -->|findings| jira[Jira]
    dd --> teams
```

## Trust boundaries and identity

| Actor | Authenticates with | Gets | Never has |
|---|---|---|---|
| GitHub Actions job | OIDC token (`id-token: write`) | Vault token for `github-<env>` (15 min), cloud role via federation | static cloud keys, cluster-admin |
| GitLab CI job | `id_tokens` (JWT) | Vault token for `gitlab-<env>`, bound to protected refs | same |
| Argo CD | in-cluster service account | sync rights for its AppProject only | rights outside the destinations of its AppProject |
| Workload pod | Kubernetes service account → Vault Kubernetes auth | its own `kv/apps/<namespace>/*` path | other apps' secrets, API token (automount only for the Vault agent) |
| Ansible run | Vault-signed SSH certificate (30 min) | SSH as `ansible` | shared private keys |
| Operator (break-glass) | AppRole with response-wrapped secret id | 15-minute token, audited | standing admin |

Production credentials are only issued to jobs running in the `prod` environment, which needs reviewer approval
first. The Vault roles bind the `environment` claim, so the approval also gates the credentials.

## Promotion of one artifact

```
build (dev) ── sha256:abc… signed + SBOM ──► dev ──► qa ──► prod (aws → azure → gcp)
                                   the same digest is promoted; nothing is rebuilt
```

Helm refuses to render without `image.digest`. Kyverno verifies the Cosign signature (keyless, workflow identity
of this repository) before any pod starts.

## Progressive delivery

`helm/application` renders an Argo `Rollout` when `strategy: canary|bluegreen`. Canary steps are 10 → 25 → 50 → 100 %,
with an `AnalysisTemplate` that queries the Datadog error rate. A failed analysis aborts the rollout and keeps the
stable ReplicaSet serving traffic. The deploy job sees `Degraded` and fails, and the `release-failed` card goes out.

## Where state lives

| State | Location | Protection |
|---|---|---|
| Terraform state | S3 (+ native lockfile) / Azure Blob / GCS, one key per cloud/env/component | KMS/CMEK, versioning, no public access, Entra ID-only auth |
| Secrets | Vault KV v2 (CAS), dynamic engines | Raft HA, cloud KMS auto-unseal, audit device |
| Desired cluster state | Git (`helm/application/environments/*.yaml`) | Protected branches, signed commits |
| Backups | Velero → per-cloud bucket | KMS, versioning, DR drill (`tests/disaster-recovery`) |
| Findings | Jira (deduplicated by fingerprint), CI artifacts (30 days) | Project permissions |

## Platform parity

The two CI platforms are interchangeable front ends. Choose **one** of them to deploy to a given environment, as
the framework advises: running both against the same environment creates two sources of truth.
