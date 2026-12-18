"""Security gate: decide whether a pipeline may promote, given findings, branch policy, baseline and exceptions."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date
from pathlib import Path

import yaml

from pipeline_kit.findings import SEVERITIES, Finding

ROOT = Path(__file__).resolve().parents[2]
POLICY = ROOT / "security/policies/gate-policy.yaml"
EXCEPTIONS = ROOT / "governance/policies/vulnerability-exceptions.yaml"
REQUIRED_EXCEPTION_FIELDS = ["id", "finding", "scope", "justification", "compensating_controls", "approved_by", "jira",
                             "created", "expires", "remediation_deadline"]


def branch_class(branch: str) -> str:
    b = branch.removeprefix("refs/heads/")
    if b in ("main", "master") or b.startswith("release/"):
        return "main"
    if b.startswith("hotfix/"):
        return "hotfix"
    if b in ("predev", "dev", "qa"):
        return b
    return "feature"


@dataclass
class Exception_:
    id: str
    finding: str
    component: str | None
    scope: list[str]
    expires: date

    def covers(self, f: Finding, today: date, project: str) -> bool:
        return (f.rule_id == self.finding and today <= self.expires
                and (not self.component or self.component == f.component)
                and (not self.scope or any(project.startswith(s) for s in self.scope)))


def load_policy(path: Path = POLICY) -> dict:
    return yaml.safe_load(path.read_text())


def validate_exceptions(path: Path = EXCEPTIONS, policy: dict | None = None, today: date | None = None) -> list[str]:
    """Return problems with the exceptions file (empty list = valid)."""
    policy = policy or load_policy()
    today = today or date.today()
    doc = yaml.safe_load(path.read_text()) or {}
    problems, seen = [], set()
    for e in doc.get("exceptions", []) or []:
        eid = e.get("id", "?")
        missing = [k for k in REQUIRED_EXCEPTION_FIELDS if not e.get(k)]
        if missing:
            problems.append(f"{eid}: missing {', '.join(missing)}")
        if eid in seen:
            problems.append(f"{eid}: duplicate id")
        seen.add(eid)
        appr = e.get("approved_by") or {}
        if not (appr.get("security") and appr.get("risk_owner")):
            problems.append(f"{eid}: needs approval from both the security team and the risk owner")
        if appr.get("security") and appr.get("security") == appr.get("risk_owner"):
            problems.append(f"{eid}: security approver and risk owner must be different people")
        if e.get("category") in policy.get("non_exceptionable", []):
            problems.append(f"{eid}: {e['category']} findings cannot be excepted; rotate and remediate")
        created, expires = e.get("created"), e.get("expires")
        if isinstance(created, date) and isinstance(expires, date):
            if (expires - created).days > 90:
                problems.append(f"{eid}: exceptions may last at most 90 days")
            if expires < created:
                problems.append(f"{eid}: expires before it was created")
    return problems


def load_exceptions(path: Path = EXCEPTIONS) -> list[Exception_]:
    doc = yaml.safe_load(path.read_text()) or {}
    return [Exception_(e["id"], e["finding"], e.get("component"), e.get("scope") or [], e["expires"])
            for e in doc.get("exceptions", []) or []]


@dataclass
class GateResult:
    branch: str
    blocked: bool
    blocking: list[Finding] = field(default_factory=list)
    new_critical: list[Finding] = field(default_factory=list)
    to_ticket: list[Finding] = field(default_factory=list)
    excepted: list[tuple[Finding, str]] = field(default_factory=list)
    counts: dict = field(default_factory=dict)
    reasons: list[str] = field(default_factory=list)
    unfixed: list[Finding] = field(default_factory=list)

    @property
    def outcome(self) -> str:
        """Diagram vocabulary: 'No Critical Vulnerabilities' or 'New Critical Vulnerabilities'."""
        return "new_critical_vulnerabilities" if self.blocked else "no_critical_vulnerabilities"

    def summary(self) -> dict:
        return {"branch": self.branch, "outcome": self.outcome, "blocked": self.blocked, "counts": self.counts,
                "reasons": self.reasons, "blocking": [f.as_dict() for f in self.blocking],
                "tickets": [f.fingerprint for f in self.to_ticket],
                "excepted": [{"finding": f.rule_id, "exception": eid} for f, eid in self.excepted],
                "unfixed_tracked": len(self.unfixed)}


def evaluate(findings: list[Finding], branch: str, *, baseline: set[str] | None = None, project: str = "",
             policy: dict | None = None, exceptions: list[Exception_] | None = None, today: date | None = None) -> GateResult:
    policy = policy or load_policy()
    exceptions = load_exceptions() if exceptions is None else exceptions
    today = today or date.today()
    cls = branch_class(branch)
    rules = policy["branches"][cls]
    threshold = rules.get("block_severity")
    ticket_threshold = rules.get("ticket_severity")
    new_only = cls in policy.get("new_only_branches", []) and baseline is not None
    non_exc = set(policy.get("non_exceptionable", []))
    block_unfixed = policy.get("block_unfixed_vulnerabilities", True)
    res = GateResult(branch=branch, blocked=False, counts={s: 0 for s in SEVERITIES})

    for f in findings:
        res.counts[f.severity] += 1
        is_new = baseline is None or f.fingerprint not in baseline
        exc = next((e for e in exceptions if e.covers(f, today, project)), None) if f.category not in non_exc else None
        by_category = f.category in rules.get("block_on", [])
        by_severity = threshold is not None and f.rank >= SEVERITIES.index(threshold) and (is_new or not new_only)
        if f.category == "vulnerability" and not f.fix and not block_unfixed:
            by_severity = False  # no upstream fix yet: tracked (ticket + counts), not blocking
            res.unfixed.append(f)
        if (by_category or by_severity) and exc is None:
            res.blocking.append(f)
            if f.severity == "critical":
                res.new_critical.append(f)
        elif exc is not None and (by_category or by_severity):
            res.excepted.append((f, exc.id))
        if ticket_threshold and f.rank >= SEVERITIES.index(ticket_threshold) and exc is None:
            res.to_ticket.append(f)
    if res.blocking:
        res.blocked = True
        kinds = sorted({f.category for f in res.blocking})
        res.reasons.append(f"{len(res.blocking)} blocking finding(s) on {cls}: {', '.join(kinds)}")
    return res
