# Contributing

## Branches

Work flows through the branches in the pipeline diagram (`docs/diagrams/gitlab-pipeline.pdf`):

```
feature/PROJ-123-short-desc ─┐
bugfix/PROJ-124-…            ├─► predev ─► dev ─► qa ─► main
security/PROJ-125-…          ┘                         ▲
hotfix/PROJ-126-… (cut from main) ─────────────────────┘ then back-merged to qa, dev, predev
release/vX.Y.Z (optional stabilisation branch)
```

Branch names are checked by `python -m pipeline_kit check-branch` and by server-side rules
(`governance/github/rulesets.tf`, `governance/gitlab/push-rules.tf`).

## Commits

[Conventional Commits](https://www.conventionalcommits.org/) with a Jira key for functional changes:

```
feat(payments): add refund endpoint PROJ-123
fix(gate): treat secrets as non-exceptionable PROJ-130
docs: explain the approval matrix
```

`feat`, `fix` and `sec` need a Jira key. Commits must be signed on protected branches.

## Before you open a pull/merge request

```bash
make setup          # python dev dependencies + pre-commit hooks
make test           # unit, integration, end-to-end, policy and repository-security tests
make lint           # ruff, yamllint, ansible-lint
make validate       # terraform fmt/validate, helm, kustomize + kubeconform, conftest, kyverno (tools required)
```

## Reviews and approvals

See `governance/policies/approval-matrix.yaml`. In short: one reviewer into predev/dev, code owners into qa,
two approvers (release manager + leadership) into main, and security plus a risk owner for any exception.
Approvals reset when new commits are pushed, and you cannot approve your own change.

## Security exceptions

Add an entry to `governance/policies/vulnerability-exceptions.yaml` (max 90 days, security and risk-owner
approvals from two different people, never for secrets) and run `python -m pipeline_kit validate-exceptions`.
