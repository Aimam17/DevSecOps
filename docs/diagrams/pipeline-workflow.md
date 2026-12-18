# Git workflow and pipeline diagram

The original diagram is kept unchanged as [`gitlab-pipeline.pdf`](gitlab-pipeline.pdf), with a rendered
[`gitlab-pipeline.png`](gitlab-pipeline.png). Below it is redrawn in Mermaid (renders on GitHub and GitLab),
and every box is mapped to the code that implements it.

![GitLab pipeline diagram](gitlab-pipeline.png)

## Centralized pipeline (Predev → Dev → QA)

```mermaid
flowchart LR
    classDef branch fill:#cfe2ff,stroke:#333,color:#000
    classDef scan fill:#c8f2c8,stroke:#333,color:#000
    classDef policy fill:#ffd6d6,stroke:#333,color:#000
    classDef alert fill:#fff8c4,stroke:#333,color:#000
    classDef jira fill:#fff1d6,stroke:#333,color:#000
    classDef mr fill:#efd6ff,stroke:#333,color:#000
    classDef teams fill:#e7e3ff,stroke:#5b5fc7,color:#000

    PD((Predev Branch)):::branch
    PDS{Security Scans jobs}:::scan --> PDR[Report]:::scan --> PDA((Critical Alert)):::alert --> PDT[Microsoft Teams]:::teams
    PD --> PDS
    PDR -- Fix Vulnerabilities --> PD
    PDT -. Hotfix .-> PD

    PD -- Merge Request --> DSP{Dev Security Scan Policy}:::policy
    PDR -- results --> DSP
    DSP -- No Critical Vulnerabilities --> DV((Dev Branch)):::branch
    DSP -- New Critical Vulnerabilities --> DLA{Dev-Lead Approval}:::policy
    DLA -- Yes --> DV
    DLA -- No --> PD

    DVS{Security Scans jobs}:::scan --> DVR[Report]:::scan --> DVA((Critical Alert)):::alert --> DVT[Microsoft Teams]:::teams
    DV --> DVS
    DVR -- Fix Vulnerabilities --> DV
    DVT -. Hotfix .-> DV

    DV -- Auto Deploy --> QA((QA Branch)):::branch
    QAS{Security Scans jobs}:::scan --> QAR[Report]:::scan --> QAA((Critical Alert)):::alert --> QAT[Microsoft Teams]:::teams
    QA --> QAS
    QAR -- Fix Vulnerabilities --> QA
    QAT -. Hotfix .-> QA

    QA --> MRC[Merge Request Creation]:::mr
    MRC --> MRA((MR Error Alert)):::alert --> MRT[Microsoft Teams]:::teams
    MRC -- New Critical Vulnerabilities --> JT[Jira ticket creation for conflicts / criticals]:::jira
    QA --> QAP[QA Pipeline - code test]:::scan
```

## Release pipeline (QA → main/master)

```mermaid
flowchart LR
    classDef branch fill:#cfe2ff,stroke:#333,color:#000
    classDef scan fill:#c8f2c8,stroke:#333,color:#000
    classDef policy fill:#ffd6d6,stroke:#333,color:#000
    classDef alert fill:#fff8c4,stroke:#333,color:#000
    classDef jira fill:#fff1d6,stroke:#333,color:#000
    classDef mr fill:#efd6ff,stroke:#333,color:#000
    classDef deploy fill:#dcdcff,stroke:#333,color:#000
    classDef teams fill:#e7e3ff,stroke:#5b5fc7,color:#000

    QAP[QA Pipeline - code test]:::scan -- Test Failed --> QPA((QA Pipeline Alert)):::alert --> QPT[Microsoft Teams]:::teams
    QAP -- QA status --> QPS{QA Pipeline success}:::jira
    QPS -- success --> MRC2[Merge Request Creation]:::mr
    JT[Jira ticket creation for conflicts / criticals]:::jira --> TC{Has the ticket been closed?}:::jira
    TC -- Yes --> RR[Release Repos - Release Preparation]:::jira --> MRC2
    TC -- No --> LSA{Leadership + Security Approvals}:::policy
    MRC2 --> MSP{Master Security Scan Policy}:::policy
    MSP --> MG[Merge]:::mr
    MSP -- New Critical Vulnerabilities --> LSA
    LSA -- yes --> MG
    LSA -- No --> JT
    MG --> BD[Bulk Deploy]:::deploy
    BD -- Release Failed --> RA((Release Alert)):::alert --> RT[Microsoft Teams]:::teams
    BD --> MB((Master branch)):::branch
    MB --> MS{Security Scans jobs}:::scan --> MR[Report]:::scan --> MA((Critical Alert)):::alert --> MT[Microsoft Teams]:::teams
    MR -- Fix Vulnerabilities --> MB
    MT -. Hotfix .-> MB
```

## Where each box is implemented

All decisions are made by one module, [`scripts/pipeline_kit`](../../scripts/pipeline_kit), so GitLab and GitHub
behave identically. `promote` exits `0` to proceed, `1` to block and `2` to wait for an approval.

| Diagram element | Decision code | GitLab | GitHub Actions |
|---|---|---|---|
| Security Scans jobs → Report | scanners + `pipeline_kit gate` | `.gitlab/templates/security-scanning.yml` | `reusable-security.yml` |
| Critical Alert → Microsoft Teams | `promotion.branch_scan`, card `security-alert` | `*-critical-alert` / `hotfix-alert` jobs | `failure-alert` jobs, `teams-notification` action |
| Fix Vulnerabilities / Hotfix | `promotion.hotfix` | `.gitlab/pipelines/hotfix.yml` | `hotfix.yml` |
| Predev → Merge Request → **Dev Security Scan Policy** | `promotion.predev_to_dev` (policy `predev`, new criticals only, baseline from `dev`) | `dev-security-scan-policy` + approval policy in `.gitlab/policies/security-policy.yml` | `ci.yml` → `promotion` |
| **Dev-Lead Approval** (Yes → Dev, No → Predev) | `--dev-lead-approved` | MR approval rule added by the scan result policy (`scripts/ci/gitlab-mr-approved.sh`) | `approval` job, `security-approval` environment |
| Dev Branch → **Auto Deploy** → QA | `promotion.dev_to_qa` | `deploy-dev`, `auto-deploy-to-qa` (MR set to auto-merge) | `cd.yml` → `deploy`, `promote` (opens dev → qa PR) |
| QA → **Merge Request Creation** → MR Error Alert | `promotion.qa_pipeline(mr_created=False)`, card `mr-error-alert` | `release-preparation` | `cd.yml` → `promote` |
| New Critical → **Jira ticket creation** | `jira.sync` (deduplicated by fingerprint label) | `jira-tickets` | `cd.yml` → `promote` (qa) |
| **QA Pipeline (code test)** → Test Failed → QA Pipeline Alert | `promotion.qa_pipeline(tests_passed=False)`, card `qa-pipeline-alert` | `qa-integration`, `api-contract`, `qa-performance`, `zap-baseline`, `qa-pipeline-alert` | `cd.yml` → `qa-tests`, `failure-alert` |
| **Has the ticket been closed?** | `integrations/jira/validate-ticket.py` → `--open-critical-tickets` | `qa-status` | `cd.yml` → `promote` |
| Yes → **Release Repos (Release Preparation)** | `promotion.qa_pipeline` → `release` | `release-preparation` (opens qa → main MR) | `cd.yml` → `promote` (opens qa → main PR) |
| No → **Leadership + Security Approvals** | `approvals_required=[leadership, security]`, two distinct people | `Master Security Scan Policy` approval rule | `leadership-security-approval` job |
| **Master Security Scan Policy** (main blocks on high and critical) | `promotion.release` | `master-security-scan-policy` | `production-release.yml` → `master-security-scan-policy`, `decision` |
| Merge → **Bulk Deploy** → Release Failed → Release Alert | `promotion.release(deploy_ok=False)`, card `release-failed` | `bulk-deploy`, `release-status`, `release-alert`, `rollback-prod` | `bulk-deploy`, `release-status` |
| Master branch → scans → Critical Alert / Hotfix | `promotion.branch_scan(..., "main")` | `production.yml` on `main` | `production-release.yml` on `main` |

### Rules beyond the original diagram

These come from the framework document and are enforced on top of the diagram:

- **Exposed credentials can never be approved through.** A secret finding blocks at every step, even with dev-lead,
  leadership or emergency approval, until it has been rotated and removed (`tests/end-to-end`).
- **"New" criticals.** Predev and dev compare against the target branch's baseline, so a dev lead approves only what
  the change introduces. QA and main judge everything that is present.
- **Exceptions** are time-limited (90 days at most), need two different approvers and never cover secrets
  (`governance/policies/vulnerability-exceptions.yaml`).
- **The same signed digest** is promoted from dev to qa to prod. Kyverno refuses unsigned images at admission.
