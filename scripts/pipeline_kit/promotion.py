"""Promotion rules: the GitLab pipeline diagram (docs/diagrams/gitlab-pipeline.pdf) as executable logic.

Centralized pipeline:  PreDev --MR--> Dev security scan policy --> Dev --auto deploy--> QA
Release pipeline:      QA pipeline (code test) --> release preparation --> MR --> Master security scan policy
                       --> Merge --> Bulk deploy --> Master

Every decision returns an Outcome naming the diagram edge it follows, the Teams alerts and Jira tickets it
raises, and the approvals still required. Both CI platforms call these functions, so the diagram is the
single source of truth and every edge has a unit test (tests/unit/test_promotion.py).
"""

from __future__ import annotations

from dataclasses import dataclass, field

from pipeline_kit.gate import GateResult


@dataclass
class Outcome:
    action: str  # merge | deploy | block | await_approval | release | return_to_source
    edge: str  # the diagram edge followed, e.g. "Dev-Lead Approval -> Yes -> Dev Branch"
    next_branch: str | None = None
    alerts: list[str] = field(default_factory=list)  # Teams templates: critical-alert, qa-pipeline-alert, ...
    tickets: list[str] = field(default_factory=list)  # finding fingerprints that need Jira tickets
    approvals_required: list[str] = field(default_factory=list)

    @property
    def proceed(self) -> bool:
        return self.action in ("merge", "deploy", "release")

    def as_dict(self) -> dict:
        return {"action": self.action, "proceed": self.proceed, "edge": self.edge, "next_branch": self.next_branch,
                "alerts": self.alerts, "tickets": self.tickets, "approvals_required": self.approvals_required}


def _has_secret(gate: GateResult) -> bool:
    return any(f.category == "secret" for f in gate.blocking)


def branch_scan(gate: GateResult, branch: str) -> Outcome:
    """Security scan jobs -> Report -> (critical) Teams critical alert + fix vulnerabilities / hotfix."""
    if gate.blocked:
        return Outcome("block", f"{branch}: Security Scans -> Report -> Critical Alert -> Fix Vulnerabilities / Hotfix",
                       alerts=["security-alert"], tickets=[f.fingerprint for f in gate.to_ticket])
    return Outcome("merge", f"{branch}: Security Scans -> Report (no criticals)", next_branch=branch)


def predev_to_dev(gate: GateResult, dev_lead_approved: bool | None) -> Outcome:
    """Merge Request -> Dev Security Scan Policy -> (No Critical) Dev | (New Critical) Dev-Lead Approval."""
    if not gate.blocked:
        return Outcome("merge", "Dev Security Scan Policy -> No Critical Vulnerabilities -> Dev Branch", next_branch="dev")
    if any(f.category == "secret" for f in gate.blocking):
        # An exposed credential is never approved through: rotate it first.
        return Outcome("return_to_source", "New Critical (secret) -> Fix Vulnerabilities -> Predev Branch",
                       next_branch="predev", alerts=["security-alert"])
    if dev_lead_approved is None:
        return Outcome("await_approval", "New Critical Vulnerabilities -> Dev-Lead Approval",
                       alerts=["security-alert"], approvals_required=["dev-lead"])
    if dev_lead_approved:
        return Outcome("merge", "Dev-Lead Approval -> Yes -> Dev Branch", next_branch="dev", alerts=["security-alert"],
                       tickets=[f.fingerprint for f in gate.new_critical])
    return Outcome("return_to_source", "Dev-Lead Approval -> No -> Predev Branch (fix vulnerabilities)",
                   next_branch="predev", alerts=["security-alert"])


def dev_to_qa(dev_pipeline_ok: bool, gate: GateResult) -> Outcome:
    """Dev Branch -> Auto Deploy -> QA Branch, only on a green pipeline with no new criticals."""
    if not dev_pipeline_ok:
        return Outcome("block", "Dev pipeline failed -> Pipeline Alert", alerts=["pipeline-failure"])
    if gate.blocked:
        return Outcome("block", "Dev: New Critical Vulnerabilities -> Critical Alert -> Hotfix", alerts=["security-alert"])
    return Outcome("deploy", "Dev Branch -> Auto Deploy -> QA Branch", next_branch="qa")


def qa_pipeline(tests_passed: bool, gate: GateResult, mr_created: bool, open_critical_tickets: int,
                leadership_security_approved: bool | None = None) -> Outcome:
    """QA Branch -> QA Pipeline (code test) -> QA status -> 'Has the ticket been closed?' -> Release Preparation."""
    if not mr_created:
        return Outcome("block", "QA Branch -> Merge Request Creation -> MR Error Alert", alerts=["mr-error-alert"])
    if not tests_passed:
        return Outcome("block", "QA Pipeline (code test) -> Test Failed -> QA Pipeline Alert", alerts=["qa-pipeline-alert"])
    tickets = [f.fingerprint for f in gate.to_ticket]
    if _has_secret(gate):
        return Outcome("block", "QA: exposed credential -> rotate and remove (not approvable)", alerts=["security-alert"],
                       tickets=tickets)
    if gate.blocked or open_critical_tickets > 0:
        # New Critical Vulnerabilities -> Jira ticket creation for conflicts/criticals -> Has the ticket been closed?
        if leadership_security_approved is None:
            return Outcome("await_approval", "Jira ticket open -> Has the ticket been closed? No -> Leadership + Security Approvals",
                           alerts=["security-alert"] if gate.blocked else [], tickets=tickets,
                           approvals_required=["leadership", "security"])
        if leadership_security_approved:
            return Outcome("release", "Leadership + Security Approvals -> yes -> Merge (release exception)",
                           next_branch="main", tickets=tickets)
        return Outcome("block", "Leadership + Security Approvals -> No -> remediate and close the ticket", tickets=tickets)
    return Outcome("release", "QA Pipeline success -> Has the ticket been closed? Yes -> Release Repos (Release Preparation)",
                   next_branch="main", tickets=tickets)


def release(master_gate: GateResult, leadership_security_approved: bool | None, deploy_ok: bool | None = None) -> Outcome:
    """Merge Request Creation -> Master Security Scan Policy -> Merge -> Bulk Deploy -> Master branch."""
    if _has_secret(master_gate):
        return Outcome("block", "Master Security Scan Policy -> exposed credential -> rotate and remove (not approvable)",
                       next_branch="qa", alerts=["security-alert"], tickets=[f.fingerprint for f in master_gate.to_ticket])
    if master_gate.blocked:
        if leadership_security_approved is None:
            return Outcome("await_approval", "Master Security Scan Policy -> New Critical Vulnerabilities -> Leadership + Security Approvals",
                           alerts=["security-alert"], tickets=[f.fingerprint for f in master_gate.to_ticket],
                           approvals_required=["leadership", "security"])
        if not leadership_security_approved:
            return Outcome("block", "Leadership + Security Approvals -> No -> Jira ticket for conflicts/criticals (remediate in QA)", next_branch="qa",
                           alerts=["security-alert"], tickets=[f.fingerprint for f in master_gate.to_ticket])
    if deploy_ok is None:
        return Outcome("merge", "Master Security Scan Policy -> Merge -> Bulk Deploy", next_branch="main",
                       approvals_required=["release-manager", "codeowners"])
    if not deploy_ok:
        return Outcome("block", "Bulk Deploy -> Release Failed -> Release Alert (halt rollout)", alerts=["release-failed"])
    return Outcome("release", "Bulk Deploy -> Master branch", next_branch="main", alerts=["release-status"])


def hotfix(gate: GateResult, emergency_approved: bool | None) -> Outcome:
    """Hotfix path from any Critical Alert: emergency approvers, still scanned, never skips secret detection."""
    if any(f.category == "secret" for f in gate.blocking):
        return Outcome("block", "Hotfix contains a secret -> blocked (rotate credentials)", alerts=["security-alert"])
    if emergency_approved is None:
        return Outcome("await_approval", "Hotfix -> designated emergency approvers", approvals_required=["emergency-approver"])
    if not emergency_approved:
        return Outcome("block", "Hotfix -> emergency approval refused")
    return Outcome("release", "Hotfix -> approved -> Master branch (backport to dev)", next_branch="main",
                   alerts=["release-status"], tickets=[f.fingerprint for f in gate.to_ticket])
