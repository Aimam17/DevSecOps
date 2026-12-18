# Prerequisites

## Local tooling

| Tool | Used for | Version tested in CI |
|---|---|---|
| Python | pipeline_kit, tests, sample-api | 3.13 |
| Terraform | IaC validate/test/plan | latest 1.x via `hashicorp/setup-terraform` (`>= 1.10` required for S3 native locking) |
| Helm, kubectl | chart render, kustomize | Helm 3, kubectl from runner |
| kubeconform, conftest, kyverno CLI, actionlint, gitleaks, trivy | validation | pinned in `scripts/ci/install-tools.sh` |
| ansible-core, ansible-lint, molecule (+ Docker) | Ansible | latest |
| Docker or BuildKit | image builds | any recent |

`make setup` installs the Python side. `scripts/ci/install-tools.sh <tool>…` installs the pinned CLIs.

## Accounts and services (for real deployments)

| Service | What you need | Used by |
|---|---|---|
| AWS / Azure / GCP | One account, subscription or project per environment, with permission to run the bootstrap | `terraform/bootstrap`, `terraform/environments` |
| HashiCorp Vault | An HA cluster (or `terraform/modules/shared/vault`) and an admin able to apply `vault/terraform` | all credentials |
| Argo CD | Installed in each cluster, plus a project-scoped token stored in Vault | deployments |
| Datadog | API key and app key in Vault (`kv/platform/datadog`) | monitoring, agents, Rollout analysis |
| Microsoft Teams | A Workflows (Power Automate) webhook in Vault (`kv/shared/notifications`) | alerts |
| Jira Cloud | Bot user and API token in Vault, and a `SEC` project | tickets |

Without these, the pipelines run in **dry-run mode**. Scans, the gate and the decisions all run, cards are printed
instead of sent, and deployments show the digest they would pin.

### GitHub repository variables (Settings → Variables)

`VAULT_ADDR`, `ARGOCD_SERVER`, `QA_APP_URL`, `CLOUD_DEPLOY_ENABLED=true`, `AWS_PLAN_ROLE_ARN`, `AWS_APPLY_ROLE_ARN`,
`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `GCP_WORKLOAD_IDENTITY_PROVIDER`,
`GCP_PLAN_SERVICE_ACCOUNT`, `GCP_APPLY_SERVICE_ACCOUNT`. These are identifiers, not secrets. No secret needs to be
stored in GitHub.

### GitLab CI/CD variables

`GITLAB_API_TOKEN` (project access token, `api` scope, masked + protected), `GITOPS_PUSH_TOKEN`,
`ARGOCD_SERVER`, `GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_SERVICE_ACCOUNT`, `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`.

## Platform tier requirements

Some controls depend on your subscription tier. Where a tier is missing, the pipeline check still runs and only the
server-side enforcement is lost.

| Control | GitLab | GitHub |
|---|---|---|
| Protected branches, push rules (basic) | Free | Free (public) / Pro+ (private) |
| Push rules: reject unsigned commits, secret prevention | Premium | rulesets: `required_signatures` (Team+ for private) |
| MR approval rules, code-owner approval | Premium | Free (public) / Team+ (private) |
| Scan execution / merge request approval policies (`.gitlab/policies`) | Ultimate | n/a, `ci.yml` promotion + environments instead |
| Deployment approvals on protected environments | Premium | Environments with reviewers: public repos or Enterprise |
| Code scanning upload (SARIF) | Ultimate (security dashboard) | Free on public repos / GHAS on private |
| Organization rulesets and settings | n/a | Organization (Team+) |

Without environment reviewers, the `security-approval`, `emergency-approval` and `prod` environments still exist
and record every deployment. Enforce approval with branch protection on `main` instead.
