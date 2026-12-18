# Onboarding an application (primary demonstration)

The framework's main use: a team chooses a cloud and gets standardized infrastructure, CI/CD, security, secrets,
monitoring and release governance without writing any pipeline logic. `applications/sample-api` is the worked
example. The steps below onboard a new service called `orders-api`.

## 1. Pick a cloud and environment set

Add the service to the environment stacks (`ecr`/registry repositories) and apply them through the normal pipeline:

```hcl
# terraform/environments/aws/dev/main.tf
module "ecr" {
  repositories = ["sample-api", "orders-api"]
}
```

## 2. Consume the pipeline (version-pinned)

**GitLab** (application repository `.gitlab-ci.yml`):

```yaml
include:
  - project: platform/devsecops
    ref: v1.0.0                       # pinned framework release
    file:
      - .gitlab/templates/authentication.yml
      - .gitlab/templates/validation.yml
      - .gitlab/templates/security-scanning.yml
      - .gitlab/templates/docker-build.yml
      - .gitlab/templates/kubernetes-deploy.yml
      - .gitlab/templates/notifications.yml
  - project: platform/devsecops
    ref: v1.0.0
    file: .gitlab/pipelines/dev.yml
    rules:
      - if: $CI_COMMIT_BRANCH == "dev"
```

**GitHub** (application repository workflow):

```yaml
jobs:
  security:
    uses: Aimam17/DevSecOps/.github/workflows/reusable-security.yml@v1.0.0
    with:
      branch-class: dev
      framework-ref: v1.0.0          # policies, scanner configs and pipeline_kit come from the same pinned release
```

## 3. Secrets

Write runtime secrets to Vault and bind a role to the service account:

```bash
vault kv put -cas=0 kv/apps/orders-api/app DATABASE_URL=... PAYMENTS_API_KEY=...
# add a vault_kubernetes_auth_backend_role "orders-api" in vault/terraform/roles.tf (via MR)
```

The pod reads `/vault/secrets/app.env`, which the Vault agent renders. `/readyz` reports ready only once that file
exists.

## 4. Deploy definition

Copy `helm/application/environments/*.yaml` and set `name: orders-api` and `vault.secretPath`. Then add an
element to `argocd/applicationsets/sample-api.yaml`, or create an equivalent ApplicationSet for the service. The
digest is filled in by the pipeline.

## 5. Monitoring

Add the service to `monitoring/datadog/terraform` → `var.services`. It inherits error-rate and latency monitors,
an availability SLO and a synthetic health check, all routed to Teams.

## 6. Walk it through the diagram

```bash
git switch -c feature/PROJ-200-orders-api predev
# … commit …   →  MR into predev  →  MR predev → dev (Dev Security Scan Policy)
# dev pipeline builds, signs, deploys dev and opens dev → qa
# qa pipeline: tests, DAST, Jira for criticals, opens qa → main
# main: Master Security Scan Policy → approvals → Bulk Deploy
```

To see the controls working without a cloud, run `make gate-demo` locally. It gates a build that contains a
critical CVE and shows the Dev-Lead Approval decision.
