# Security policy

## Reporting a vulnerability

Please do not open a public issue for security problems. Use GitHub's **private vulnerability reporting**
(Security tab → "Report a vulnerability") for this repository. Include the affected path, how to reproduce it,
and the impact you expect. You will get an acknowledgement within 3 business days.

## If you find a credential in this repository or its history

Treat it as compromised. Follow [docs/runbooks/secret-leak.md](docs/runbooks/secret-leak.md):
revoke and rotate first, then remove it from the code, then assess access logs. Exposed credentials are not
eligible for vulnerability exceptions and cannot be approved through any pipeline gate.

## What this repository commits to

- No cloud credentials, Vault root tokens, Datadog keys, Jira tokens or Teams webhook URLs in Git. CI receives
  short-lived credentials through OIDC federation and Vault; `tests/security` and Gitleaks enforce this.
- Every image deployed by the pipelines is scanned, has an SBOM attestation and a keyless Cosign signature, and
  is admitted by Kyverno only when the signature verifies.
- Critical findings block promotion. Exceptions are time-limited (≤ 90 days), need two different approvers
  (security and the risk owner) and live in `governance/policies/vulnerability-exceptions.yaml`.
- Production changes require human approval (see the approval matrix).

## Response targets (remediation SLA)

| Severity | Fix within |
|---|---|
| Critical | 7 days |
| High | 30 days |
| Medium | 90 days |
| Low | 180 days |

These are the defaults in `security/policies/gate-policy.yaml` and the due dates set on Jira tickets.

## Scope

The framework code, pipelines and example infrastructure in this repository. The sample application is a
demonstration service and holds no real data.
