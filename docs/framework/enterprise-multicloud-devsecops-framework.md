# Enterprise Multi-Cloud DevSecOps Framework

**Repository blueprint and implementation proposal**
GitLab CI/CD | GitHub Actions | AWS | Azure | GCP

> This is the framework document converted to Markdown. The original PDF is
> [Enterprise_Multicloud_DevSecOps_Framework.pdf](Enterprise_Multicloud_DevSecOps_Framework.pdf).
> The text of each section is unchanged. The **In this repository** notes were added afterwards to show where each
> section is implemented.

---

## Executive overview

A reusable, security-first framework for infrastructure provisioning, application delivery, release governance,
configuration management and observability. The uploaded GitLab pipeline diagram is the baseline: PreDev, Dev, QA
and Master promotion; security scans; lead and security approvals; Jira tickets; Teams alerts; release preparation
and bulk deployment.

This proposal extends that baseline with Terraform, Ansible, Docker, Kubernetes, Vault, Datadog, GitOps,
supply-chain security and recovery controls. It is a proposed architecture, not an implemented or tested codebase.

### Design principles

Least privilege, short-lived identity, immutable artifacts, policy as code, reusable pipelines, auditable approvals,
continuous monitoring and operational resilience.

> **In this repository:** the diagram is in [`docs/diagrams`](../diagrams/pipeline-workflow.md) and is implemented by
> `scripts/pipeline_kit` for both CI platforms. This repository now implements the proposal. CI validates the
> pipeline logic, tests, policies and manifests on every change. The cloud deployment paths need your own accounts:
> see [prerequisites](../prerequisites.md).

---

## 01 Core technology stack

| Technology | Purpose |
|---|---|
| Git / GitLab / GitHub Actions | Version control, centralized and reusable CI/CD workflows |
| Terraform / Ansible | Multi-cloud provisioning, configuration and CIS-aligned hardening |
| Docker / Kubernetes / Helm | Container builds, orchestration and packaging |
| Argo CD / Argo Rollouts | GitOps delivery and progressive deployment |
| HashiCorp Vault | Dynamic credentials, secrets, PKI and audit |
| AWS / Azure / GCP | EKS, AKS, GKE and cloud-native infrastructure |
| Datadog | Metrics, logs, APM, SLOs and pipeline monitoring |
| Teams / Jira | Alerts, remediation tracking and release governance |
| Trivy / SonarQube / Gitleaks / Checkov | Vulnerability, code, secret and infrastructure scanning |
| Syft / Cosign / OPA / Kyverno | SBOM, signatures and policy enforcement |

## 02 End-to-end architecture

```
Developer / Git -> Merge request / Pull request
       |
Centralized GitLab CI or GitHub Actions
       |
Validate -> Test -> Scan -> Build -> Sign -> Policy gate
       |                   Vault / OIDC -> temporary credentials
PreDev -> Dev -> QA -> Main / Master
       |
Terraform + Ansible      Helm + Argo CD
       |                        |
       +-------- AWS / Azure / GCP --------+
                 EKS / AKS / GKE
                         |
              Datadog -> Teams / Jira
```

Pipeline failures and security findings also generate direct notifications. Production deployment follows approved
release promotion.

> **In this repository:** [`docs/architecture.md`](../architecture.md).

## 03 Repository structure

```
enterprise-multicloud-devsecops/
  .github/workflows/       # GitHub reusable workflows
  .github/actions/         # Composite actions
  .gitlab/templates/       # Centralized CI templates
  .gitlab/pipelines/       # Environment and hotfix pipelines
  terraform/               # Bootstrap, modules, environments
  ansible/                 # Inventories, roles, playbooks
  docker/                  # Base images and build scripts
  kubernetes/              # Manifests, overlays, policies
  helm/                    # Application and platform charts
  argocd/                  # Applications, projects, ApplicationSets
  vault/                   # Auth, engines, policies
  security/                # Scanners and compliance policies
  governance/              # Branch, push and approval rules
  monitoring/datadog/      # Dashboards, monitors, SLOs
  integrations/teams/      # Notification templates and scripts
  integrations/jira/       # Ticket automation
  scripts/                 # Shared pipeline logic
  applications/            # Sample microservices
  tests/                   # Unit, integration, policy, recovery
  docs/                    # Architecture and runbooks
  .gitlab-ci.yml
  CODEOWNERS
  SECURITY.md
  CONTRIBUTING.md
  Makefile
  README.md
  .gitignore
  .pre-commit-config.yaml
```

Use a versioned central template repository consumed by application repositories. Pin template versions and share
scripts between CI platforms. Avoid independent GitLab and GitHub deployments to the same environment.

> **In this repository:** every directory above exists. Application repositories consume pinned versions, as shown
> in [`docs/onboarding.md`](../onboarding.md): a GitLab `include: project/ref` or GitHub
> `uses: …/reusable-security.yml@<tag>` with `framework-ref`.

## 04 Centralized CI/CD pipeline

| Stage | Implementation |
|---|---|
| Validate / authenticate | Lint, pre-commit, OIDC and Vault |
| Test / security | Unit tests, Gitleaks, SonarQube, Trivy |
| IaC validation | Terraform validate, TFLint, Checkov |
| Build / artifact security | BuildKit, SBOM, scan, Cosign signing |
| Publish / provision | Registry publication, approved Terraform apply |
| Configure / deploy | Ansible, Helm, Argo CD |
| QA / approval / release | Integration tests, DAST, Jira, protected environments |
| Verify / notify | Smoke tests, Datadog, Teams and Jira |

### 04 Pipeline templates (continued)

```
.gitlab/templates/
  authentication.yml, validation.yml, security-scanning.yml
  docker-build.yml, terraform-plan.yml, terraform-apply.yml
  ansible.yml, kubernetes-deploy.yml, qa-testing.yml
  release.yml, rollback.yml, notifications.yml
.gitlab/pipelines/
  predev.yml, dev.yml, qa.yml, production.yml, hotfix.yml
.gitlab/policies/security-policy.yml
.github/workflows/
  ci.yml, cd.yml, reusable-security.yml, reusable-terraform.yml
  reusable-docker.yml, reusable-deployment.yml
  reusable-notifications.yml, production-release.yml, hotfix.yml
.github/actions/
  vault-auth/, cloud-auth/, teams-notification/
```

GitLab uses version-pinned include templates; GitHub Actions uses workflow_call. Both consume the same policy and
deployment logic.

> **In this repository:** all of the files listed. The shared logic is `scripts/pipeline_kit` (`gate`, `promote`,
> `classify`, `approvals`, `notify`, `tickets`) and `scripts/ci/*.sh`.

## 05 Git environment hardening

| Branch | Required controls |
|---|---|
| feature/* | Local validation, pre-commit, secret detection |
| predev | Mandatory MR/PR, tests and security scans |
| dev | Dev lead approval, vulnerability gate, auto-deploy |
| qa | Integration testing, DAST, Jira validation, QA approval |
| main / master | Release approvals, signed artifacts, protected deployment |

Disable direct and force pushes to protected branches; restrict deletion; require signed commits where supported,
CODEOWNERS, successful pipelines and independent approvals. Reset approvals on new commits. Block secrets and private
keys, enforce branch naming and commit messages, protect release tags, require SSO/MFA and least-privilege RBAC, and
forward audit logs. Restrict bypass to audited emergency access.

```
feature/PROJ-123-add-vault-integration
bugfix/PROJ-124-fix-pipeline
security/PROJ-125-remediate-cve
release/v1.2.0
hotfix/PROJ-126-production-fix
```

### 05 Governance as code (continued)

```
governance/gitlab/
  projects.tf, protected-branches.tf, protected-tags.tf
  push-rules.tf, approval-rules.tf, security-policies.tf
governance/github/
  repositories.tf, rulesets.tf, environments.tf
  organization-settings.tf
governance/policies/
  branch-naming.yaml, commit-policy.yaml
  vulnerability-exceptions.yaml
```

Use Terraform and platform APIs to enforce settings. Some controls require specific subscription tiers or
provider/API support; document these prerequisites.

> **In this repository:** `governance/` as listed, plus `approval-matrix.yaml`. The tier requirements are in
> [`docs/prerequisites.md`](../prerequisites.md).

## 06 Terraform multi-cloud infrastructure

| Capability | AWS / Azure / GCP |
|---|---|
| Kubernetes | EKS / AKS / GKE |
| Registry | ECR / ACR / Artifact Registry |
| Networking | VPC / VNet / VPC |
| Identity | IAM / Entra ID / Cloud IAM |
| Storage and state | S3 / Blob Storage / Cloud Storage |
| Encryption | KMS / Key Vault Keys / Cloud KMS |
| Load balancing | ALB or NLB / Application Gateway / Cloud Load Balancing |
| Native monitoring | CloudWatch / Azure Monitor / Cloud Monitoring |
| Shared services | Datadog and Vault |

```
terraform/bootstrap/{aws,azure,gcp}/
terraform/modules/aws/{vpc,eks,ecr,iam,kms,s3}/
terraform/modules/azure/{vnet,aks,acr,identity,storage}/
terraform/modules/gcp/{vpc,gke,artifact-registry,iam,storage}/
terraform/modules/shared/{datadog,vault,governance}/
terraform/environments/{aws,azure,gcp}/{dev,qa,prod}/
```

Use versioned modules, encrypted remote state with locking, isolated state per component/environment, OIDC, private
networking, least-privilege IAM, drift detection, compliance scans, Infracost, infrastructure tests and backups.
Production applies must use the reviewed plan and commit, with stale-plan protection.

> **In this repository:** all of the paths listed, plus `terraform/.tflint.hcl`, `terraform/infracost.yml`,
> `.tftest.hcl` unit tests and `tests/infrastructure/terratest`. Applies use the saved plan artifact of the same run.

## 07 Ansible configuration and hardening

```
ansible/inventories/{aws,azure,gcp}/
ansible/playbooks/
  bootstrap.yml, hardening.yml, patching.yml
  datadog-agent.yml, runner-configuration.yml
ansible/roles/
  cis-hardening/, ssh-hardening/, firewall/, auditd/
  docker/, datadog/, gitlab-runner/
ansible/tests/molecule/
```

Enforce CIS-aligned OS settings, restricted SSH and firewall rules, security patching, auditd, least-privilege users,
hardened runners and Datadog agents. Validate with Ansible lint and Molecule. Use Ansible for self-managed VMs and
runners; use supported cloud node images and node pool configuration for managed Kubernetes.

> **In this repository:** as listed. `ansible-lint` passes the `production` profile. SSH uses Vault-signed,
> short-lived certificates.

## 08 HashiCorp Vault secrets management

```
GitLab CI / GitHub Actions / Kubernetes
            | JWT / OIDC / Kubernetes auth
         HashiCorp Vault
            |
 AWS STS | Azure credentials | GCP credentials | KV / PKI
```

```
vault/terraform/
  auth-methods.tf, secret-engines.tf, policies.tf, roles.tf
vault/policies/
  gitlab-ci.hcl, github-actions.hcl, terraform.hcl
  ansible.hcl, kubernetes.hcl
vault/kubernetes/{vault-agent,secrets-operator}/
vault/scripts/{authenticate.sh,rotate-secrets.sh}
```

Demonstrate dynamic cloud and database credentials, PKI, secret rotation, expiration, environment-specific policies
and audit logging. Configure HA, TLS, auto-unseal, backup and recovery. Never commit cloud credentials, root tokens,
Datadog keys or Teams webhook URLs.

> **In this repository:** as listed. HA, TLS and auto-unseal are in `terraform/modules/shared/vault`. The outage
> runbook is [`docs/runbooks/vault-outage.md`](../runbooks/vault-outage.md).

## 09 Docker supply-chain security

Build with multi-stage Dockerfiles and pinned minimal base images. Scan with Trivy or Grype, generate SBOM with Syft
(SPDX or CycloneDX), enforce policy, publish to a restricted registry, sign the registry digest with Cosign and verify
before deployment. Promote the same approved digest across environments. Use non-root users, read-only filesystems
where feasible, dropped capabilities and immutable tags.

```
docker/base-images/{python,nodejs,golang}/
docker/applications/Dockerfile
docker/policies/container-security.yaml
docker/scripts/{build,scan,generate-sbom,sign-image}.sh
```

> **In this repository:** as listed, plus `verify-image.sh` and Conftest Rego policies with their own tests.

## 10 Kubernetes and GitOps

```
kubernetes/base/
  deployment.yaml, service.yaml, ingress.yaml
  service-account.yaml, network-policy.yaml, hpa.yaml, pdb.yaml
kubernetes/overlays/{aws,azure,gcp}/
kubernetes/security/{rbac,kyverno,pod-security}/
kubernetes/monitoring/datadog/
helm/{application,datadog,platform-services}/
argocd/{applications,applicationsets,projects}/
```

| Capability | Implementation |
|---|---|
| Deployment | EKS, AKS, GKE; Helm and Argo CD |
| Scaling / availability | HPA, node autoscaling, PDB, topology spread |
| Network / access | Default-deny policies, RBAC, workload identity |
| Secrets / admission | Vault Agent or Secrets Operator; Kyverno or Gatekeeper |
| Rollout / recovery | Rolling, blue-green, canary; Velero and native backups |
| Monitoring / runtime | Datadog, Falco |

Use CI for building and validating artifacts, and Argo CD for deployment. Avoid direct production cluster access from
general-purpose runners.

> **In this repository:** as listed. CI never receives cluster credentials. It pins the signed digest in Git, and
> Argo CD deploys it.

## 11 Datadog observability

```
monitoring/datadog/terraform/
  monitors.tf, dashboards.tf, slos.tf, integrations.tf
monitoring/datadog/dashboards/
  cicd-performance.json, kubernetes-health.json
  multicloud-overview.json, security-overview.json
monitoring/datadog/agents/
  kubernetes-values.yaml, vm-agent.yaml
monitoring/datadog/synthetics/application-health.tf
```

Monitor CI duration, queue time and failures; infrastructure utilization; pod restarts and OOM events; application
latency, errors and throughput; security findings; Terraform drift; Vault health; deployment frequency, change failure
rate, SLOs, error budgets, recovery time and cloud costs. Provision monitors and dashboards as code.

Illustrative dashboard targets and simulated values: pipeline success 98.4%, availability 99.97%, deployments
24/week, critical findings 0, MTTR 12 minutes, three cloud clusters. These are not measured results.

## 12 Microsoft Teams and Jira automation

```
integrations/teams/
  notify.py, security-alert.json, pipeline-failure.json
  release-status.json
integrations/jira/
  create-ticket.py, update-ticket.py, validate-ticket.py
  deduplicate-findings.py
```

| Event | Response |
|---|---|
| Critical finding / secret | Teams + Jira; block release |
| High finding | Teams + Jira; policy-dependent gate |
| Unit / QA failure | Teams; Jira for QA; block promotion |
| Terraform failure | Teams; Jira as appropriate; block apply |
| Production failure | Teams + Jira; halt rollout |
| Drift / outage | Teams + Jira; assess or halt affected rollout |
| Vault unavailable | Teams + Jira; fail securely |
| Successful release | Teams; update existing ticket |

Use supported Teams Workflows or bot integrations. Store credentials in Vault. Jira records should include
repository, commit SHA, vulnerability ID, severity, component, remediation, owner, SLA and pipeline link. Deduplicate
findings.

Example alert: Production release blocked | payment-service | QA | AWS production | Trivy | 2 critical findings |
SEC-1042. Required action: remediate, rescan and obtain approval. Example only.

> **In this repository:** eight card templates, which include the diagram's MR error and QA pipeline alerts. Jira
> tickets carry every field listed and are deduplicated by a fingerprint label. Both are tested over HTTP in
> `tests/integration`.

## 13 Security and compliance

SAST: SonarQube/Semgrep. SCA: Trivy/OWASP Dependency-Check. IaC: Checkov/Trivy. Secrets: Gitleaks. DAST: OWASP ZAP.
SBOM: Syft. Signing: Cosign. Kubernetes: Kubescape/Kyverno. Runtime: Falco/Datadog. Policy: OPA/Conftest.
Dependencies: Renovate/Dependabot. Licenses: ORT or native scanners.

Map controls to NIST 800-53, FedRAMP continuous monitoring, CIS Benchmarks, SOC 2, ISO 27001, NIST SSDF and SLSA.
These are alignment mappings, not certification or authorization claims.

> **In this repository:** the scanner configurations are in `security/scanners/`. The mapping is
> [`security/compliance/control-mapping.yaml`](../../security/compliance/control-mapping.yaml), and a test checks
> that every evidence path it cites exists.

## 14 Release governance and approvals

```
MR / PR -> Security and QA scans -> Critical findings?
  YES -> Block -> Teams + Jira -> Remediate and rescan
         or approved, time-limited exception
  NO -> Required release approvals -> Production deployment
```

| Environment / action | Approval |
|---|---|
| PreDev | Automated validation |
| Dev | Development lead |
| QA | QA lead and required code owners |
| Production | Release manager and required code owners |
| Security exception | Security team and authorized risk owner |
| Emergency hotfix | Designated emergency approvers |
| Production Terraform apply | Infrastructure owner |

Document justification, expiration, compensating controls, remediation deadline and audit trail for exceptions.
Exposed active credentials should not be eligible for routine exceptions. Preserve leadership and security approvals
from the original diagram for release exceptions.

> **In this repository:** [`governance/policies/approval-matrix.yaml`](../../governance/policies/approval-matrix.yaml),
> checked by `pipeline_kit approvals` and enforced by the platform rules in `governance/`.

## 15 CI/CD runner hardening

Use ephemeral containers or VMs, separate protected production runners, isolated untrusted PR execution, restricted
network egress, short-lived job-specific credentials, encrypted storage, signed and scanned runner images,
centralized audit logging and automatic cleanup. Disable privileged containers by default; use rootless BuildKit where
feasible. Do not share sensitive workspaces.

> **In this repository:** `ansible/roles/gitlab-runner` (non-privileged, `cap_drop ALL`) and rootless BuildKit in
> `.gitlab/templates/docker-build.yml`.

## 16 Rollback and disaster recovery

| Failure | Response |
|---|---|
| Kubernetes rollout / smoke test | Halt and restore approved version where safe |
| Canary error rate | Abort using Argo Rollouts and Datadog |
| Critical vulnerability | Block and create Jira ticket |
| Terraform drift / failure | Plan correction or reconcile state; alert |
| Vault outage | Fail securely; notify operations |
| Region / database outage | Execute approved failover or recovery runbook |

Do not automatically reverse infrastructure changes involving persistent data without impact assessment.

> **In this repository:** see [`docs/runbooks/`](../runbooks/).

## 17 Testing strategy

```
tests/{unit,integration,security,policy,end-to-end,
       performance,disaster-recovery}/
tests/infrastructure/{terraform,terratest}/
```

| Category | Tools |
|---|---|
| Unit / API | Pytest, Jest, Newman |
| Infrastructure / Ansible | Terraform Test, Terratest, Molecule |
| Kubernetes / policy | Kubeconform, Helm lint, Conftest |
| Performance / security | k6, OWASP ZAP |
| Availability / resilience | Datadog Synthetics, Chaos Mesh |

Include deliberately failing test cases to prove security gates, Jira ticketing, Teams alerts and rollback behavior.

> **In this repository:** every directory listed. There are no Jest tests yet because the sample service is
> Python; the Node.js base image is ready for one.

## 18 Implementation roadmap

| Weeks | Workstream |
|---|---|
| 1 | Repository and Git governance |
| 2-3 | Centralized CI/CD pipelines |
| 3-4 | Security and Vault integration |
| 4-6 | Multi-cloud Terraform |
| 6-7 | Ansible and Kubernetes |
| 7-8 | GitOps and release automation |
| 8-9 | Datadog, Teams and Jira |
| 9-10 | Testing and documentation |

Planning estimates for one experienced engineer: MVP 2-3 weeks; multi-cloud reference implementation 5-7 weeks;
comprehensive framework 8-10 weeks; commercial production platform 3-6+ months. Assumes access to cloud accounts, CI
platforms and tooling.

## 19 README positioning

Enterprise Multi-Cloud DevSecOps Framework: a centralized, security-first automation framework designed to
standardize infrastructure provisioning, application delivery, security governance and observability across AWS,
Azure and GCP.

Highlight reusable GitLab and GitHub workflows, Terraform modules, Ansible hardening, secure Docker builds, SBOM and
signing, EKS/AKS/GKE, Helm and Argo CD, Vault/OIDC, branch protection and push rules, CODEOWNERS, policy as code,
Datadog, Teams/Jira, progressive deployment and rollback, and compliance control mappings.

Architecture objective: reduce operational overhead and duplicated pipeline logic while enforcing standardized
security and release governance. Include setup instructions, prerequisites, architecture diagrams, sample
deployments, test evidence, troubleshooting and cost/cleanup guidance.

## 20 Engineering priorities and product evolution

| Workstream | Suggested effort |
|---|---|
| Centralized CI/CD | 20% |
| Security and Git governance | 20% |
| Multi-cloud Terraform | 20% |
| Kubernetes, Docker and GitOps | 15% |
| Vault and zero-trust authentication | 10% |
| Datadog | 5% |
| Ansible | 5% |
| Teams and Jira | 5% |

Evolution: V1 centralized pipeline framework; V2 multi-cloud automation; V3 self-service developer platform using
Backstage; V4 AI pipeline failure analysis; V5 AI vulnerability remediation and Terraform recommendations; V6
enterprise multi-tenant platform. Keep human approval for sensitive production changes.

## Final recommendation

Make application onboarding the primary demonstration: select a cloud provider and inherit standardized
infrastructure, CI/CD, security, secrets, monitoring and release governance. This is more valuable than isolated tool
demonstrations.

*Source: user-provided Gitlab pipeline diagram.pdf, page 1. The additional technologies, implementation structure,
estimates and example metrics are proposed extensions, not verified deployment results.*
