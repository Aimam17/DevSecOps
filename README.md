# Enterprise Multi-Cloud DevSecOps Framework

[![ci](https://github.com/Aimam17/DevSecOps/actions/workflows/ci.yml/badge.svg)](https://github.com/Aimam17/DevSecOps/actions/workflows/ci.yml)
[![production-release](https://github.com/Aimam17/DevSecOps/actions/workflows/production-release.yml/badge.svg)](https://github.com/Aimam17/DevSecOps/actions/workflows/production-release.yml)

A centralized, security-first automation framework designed to standardize infrastructure provisioning, application
delivery, security governance and observability across **AWS, Azure and GCP**.

It implements the [GitLab pipeline diagram](docs/diagrams/pipeline-workflow.md) (Predev → Dev → QA → Master, with
security scan policies, dev-lead and leadership + security approvals, Jira tickets and Teams alerts) on **both GitLab
CI and GitHub Actions**. One shared decision engine drives both, so the two platforms cannot drift apart.

**Architecture objective:** reduce operational overhead and duplicated pipeline logic while enforcing standardized
security and release governance.

| | |
|---|---|
| 📄 Framework document | [Markdown](docs/framework/enterprise-multicloud-devsecops-framework.md) · [original PDF](docs/framework/Enterprise_Multicloud_DevSecOps_Framework.pdf) |
| 🔀 Git workflow diagram | [Mermaid + mapping to code](docs/diagrams/pipeline-workflow.md) · [original PDF](docs/diagrams/gitlab-pipeline.pdf) · [PNG](docs/diagrams/gitlab-pipeline.png) |
| 🏗️ Architecture | [docs/architecture.md](docs/architecture.md) |
| 🚀 Onboard an application | [docs/onboarding.md](docs/onboarding.md) |

![Pipeline diagram](docs/diagrams/gitlab-pipeline.png)

## What's inside

- **Reusable pipelines:** 12 GitLab templates and 5 branch pipelines (`.gitlab/`), and 9 GitHub workflows with 3
  composite actions (`.github/`). Application repositories consume them pinned to a version.
- **Policy gate and promotion engine:** `scripts/pipeline_kit` normalizes Gitleaks, Semgrep/SARIF, Trivy, Checkov
  and ZAP output, applies the branch policy (blocking only *new* criticals on predev/dev), takes baselines and
  time-limited exceptions into account, and decides every edge of the diagram.
- **Secure Docker builds:** multi-stage, non-root, pinned bases, rootless BuildKit, Trivy scan, Syft SBOM, keyless
  Cosign signature and SBOM attestation, plus Conftest policies for Dockerfiles.
- **Kubernetes and GitOps:** Kustomize base with AWS/Azure/GCP overlays, a Helm chart with canary and blue-green via
  Argo Rollouts and Datadog analysis, Argo CD ApplicationSets, Kyverno (signed images only, hardening,
  default-deny), Pod Security `restricted`, Falco, Velero.
- **Terraform for three clouds:** modules for VPC/EKS/ECR/IAM/KMS/S3, VNet/AKS/ACR/identity/storage and
  VPC/GKE/Artifact Registry/IAM/storage, shared Datadog/Vault/governance modules, state bootstrap per cloud, and 9
  environment stacks. Private clusters, KMS everywhere, OIDC federation, no static keys.
- **Vault and OIDC:** JWT auth for GitHub and GitLab bound to repository and environment, Kubernetes auth, transit
  signing, SSH CA for Ansible, audit, and HA Raft with KMS auto-unseal.
- **Governance as code:** GitLab projects, protected branches and tags, push rules, approval rules and security
  policies; GitHub repository, rulesets, environments and organization settings; branch naming, commit policy and the
  approval matrix; CODEOWNERS.
- **Ansible hardening:** CIS-aligned, SSH, firewall, auditd, Docker, Datadog and hardened GitLab runners, with
  Molecule tests.
- **Datadog:** monitors, SLOs, 4 dashboards, synthetics and cloud integrations, all as code.
- **Teams and Jira:** 8 Adaptive Card templates, and Jira tickets with every field the framework requires,
  deduplicated by finding fingerprint.
- **Compliance:** [control mapping](security/compliance/control-mapping.yaml) to NIST 800-53, FedRAMP ConMon, CIS,
  SOC 2, ISO 27001, NIST SSDF and SLSA. *These are alignment mappings, not certification or authorization claims.*

## Quick start (no cloud account needed)

```bash
git clone https://github.com/Aimam17/DevSecOps.git && cd DevSecOps
make setup            # Python deps + pre-commit hooks
make test             # 60+ tests: unit, integration, end-to-end diagram walk, policy, repo security
make gate-demo        # watch the gate block a build with a critical CVE and ask for Dev-Lead Approval
```

`make gate-demo` produces output like this:

```
### Security gate: `dev` — BLOCKED
critical 1 · high 1 · medium 0 · low 1
- **critical** CVE-2099-1111 (trivy) openssl@3.0.11 `ghcr.io/acme/payment-service (debian 12)`
{ "action": "await_approval", "edge": "New Critical Vulnerabilities -> Dev-Lead Approval", "approvals_required": ["dev-lead"], ... }
```

With the CLI tools installed, `make validate` runs everything CI validates: Terraform, Helm, Kustomize, kubeconform,
Conftest, Kyverno and the linters.

## Setup for real deployments

1. **Prerequisites:** accounts, Vault, Argo CD, Datadog, Teams and Jira, plus the GitLab/GitHub tier requirements.
   See [docs/prerequisites.md](docs/prerequisites.md).
2. **Bootstrap state** per cloud: `terraform/bootstrap/{aws,azure,gcp}`.
3. **Configure Vault:** `vault/terraform`. Store the Teams webhook, Jira token and Datadog keys under the documented
   paths. Never put them in Git or CI variables.
4. **Apply governance:** `governance/github` and/or `governance/gitlab`.
5. **Provision environments** through the pipeline: `terraform/environments/<cloud>/<env>`.
6. **Install platform services** with Argo CD: `argocd/applications/root.yaml` (Kyverno, Rollouts, Vault Secrets
   Operator, Velero, Falco, Datadog).
7. **Onboard an application:** [docs/onboarding.md](docs/onboarding.md). The sample deployment is
   `applications/sample-api`.

Until steps 1–3 are done, pipelines run in **dry-run mode**. Scans, the gate and the decisions are real. Notifications
are printed, and deploy jobs report the signed digest they would pin.

## Test evidence

Every change runs [`ci.yml`](.github/workflows/ci.yml):

| Check | What it proves |
|---|---|
| `tests` | pipeline_kit parsers, gate, exceptions and every diagram edge. Jira and Teams over HTTP. The full diagram walk-through with the real CLI. Repository hygiene (no secrets, pinned actions, non-root images). Kubernetes policy. Compliance evidence exists |
| `gate-blocks-known-bad-build` | **deliberately failing case:** a critical CVE plus a leaked secret must be blocked |
| `kubernetes` | Kustomize overlays and the Helm chart (3 clouds × 3 envs) pass kubeconform, the chart refuses to render without a digest, Kyverno policy tests, Conftest Dockerfile policies and their unit tests |
| `terraform` | `fmt`, `validate` for every root and module, `terraform test` with mocked providers, tflint |
| `ansible` | ansible-lint (production profile) and playbook syntax |
| `actionlint` | every workflow and composite action |
| `security` → `promotion` | the repository's own code goes through the scanners, the gate and the diagram decision |
| `image` | builds the sample service, runs it read-only, smoke and Newman API contract tests, Trivy scan |

Pushes to `main` additionally build, scan, SBOM-attest and **keyless-sign** the image on GHCR, then verify the
signature.

## Repository map

```
.github/            workflows (ci, cd, reusable-*, production-release, hotfix), composite actions
.gitlab/            templates (12), pipelines (predev, dev, qa, production, hotfix), security policy
scripts/            pipeline_kit (gate, promote, classify, approvals, notify, tickets) + CI helpers
security/           gate policy, scanner configs, compliance mapping, test fixtures
governance/         gitlab/*.tf, github/*.tf, policies (branch, commit, exceptions, approval matrix)
terraform/          bootstrap, modules (aws, azure, gcp, shared), environments (3 clouds × dev/qa/prod)
vault/              terraform, policies (.hcl), kubernetes (agent, secrets operator, snapshots), scripts
docker/             base images, application Dockerfile, policies (Rego), build/scan/sbom/sign scripts
kubernetes/         base, overlays, security (rbac, kyverno, pod-security, falco), monitoring, backup
helm/               application chart, datadog values, platform services
argocd/             projects, app of apps, ApplicationSets
ansible/            inventories, playbooks, roles, molecule
monitoring/datadog/ terraform (monitors, dashboards, slos, integrations), dashboards, agents, synthetics
integrations/       teams (cards, notify.py), jira (create/update/validate/deduplicate)
applications/       sample-api (FastAPI) used as the onboarding demonstration
tests/              unit, integration, security, policy, end-to-end, performance (k6), disaster-recovery, infrastructure
docs/               architecture, diagrams, framework document, onboarding, prerequisites, runbooks, troubleshooting
```

## Operations

- [Troubleshooting](docs/troubleshooting.md)
- [Cost and cleanup](docs/cost-and-cleanup.md)
- Runbooks: [rollback](docs/runbooks/rollback.md) · [disaster recovery](docs/runbooks/disaster-recovery.md) ·
  [Vault outage](docs/runbooks/vault-outage.md) · [leaked secret](docs/runbooks/secret-leak.md) ·
  [emergency access](docs/runbooks/emergency-access.md)
- [Security policy](SECURITY.md) · [Contributing](CONTRIBUTING.md)

## Status and honesty notes

- CI validates the pipeline logic, policies, manifests, charts, Terraform (validate and plan-level tests) and
  Ansible on every change. Applying to real clouds needs your accounts. Live tests (`tests/infrastructure/terratest`)
  and the DR drill exist but run on demand.
- Dashboard figures in the framework document (for example 98.4% pipeline success or 12-minute MTTR) are
  **illustrative targets, not measured results**.
- Compliance entries are **alignment mappings, not certifications**.
- Human approval is kept for sensitive production changes. Exposed credentials can never be approved through a gate.
