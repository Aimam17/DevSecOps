"""Branch naming, commit messages and approval checks (framework sections 05 and 14)."""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
POLICIES = ROOT / "governance/policies"


def _load(name: str) -> dict:
    return yaml.safe_load((POLICIES / f"{name}.yaml").read_text())


def check_branch(name: str) -> str | None:
    """Return an error message, or None if the branch name is allowed."""
    pol = _load("branch-naming")
    name = name.removeprefix("refs/heads/")
    if name in pol["protected"]:
        return None
    if any(re.match(p, name) for p in pol["patterns"].values()):
        return None
    return (f"branch '{name}' does not match the naming policy, e.g. feature/PROJ-123-short-description, "
            "bugfix/…, security/…, hotfix/…, release/v1.2.0")


def check_commit(message: str) -> str | None:
    pol = _load("commit-policy")
    subject = message.strip().splitlines()[0] if message.strip() else ""
    if any(re.match(a, subject) for a in pol.get("allow", [])):
        return None
    if len(subject) > pol["max_subject_length"]:
        return f"subject longer than {pol['max_subject_length']} characters"
    m = re.match(pol["pattern"], subject)
    if not m:
        return f"'{subject[:60]}' is not a Conventional Commit (type(scope): PROJ-123 summary)"
    if m.group(1) in pol["require_jira_key_on"] and not re.search(pol["jira_key"], subject):
        return f"'{m.group(1)}' commits need a Jira key (e.g. PROJ-123)"
    return None


@dataclass
class Approval:
    user: str
    roles: list[str]
    sha: str


def check_approvals(gate: str, approvals: list[Approval], *, head_sha: str, author: str) -> list[str]:
    """Return the roles still missing for this gate. Stale (older-commit) and self-approvals don't count."""
    matrix = _load("approval-matrix")
    required = matrix["gates"][gate]["roles"]
    rules = matrix["rules"]
    valid = [a for a in approvals
             if (not rules["reset_on_new_commits"] or a.sha == head_sha)
             and (not rules["independent_approval"] or a.user != author)]
    missing = [r for r in required if not any(r in a.roles for a in valid)]
    if gate in ("production", "release_exception", "security_exception"):
        distinct = {a.user for a in valid if set(a.roles) & set(required)}
        if not missing and len(distinct) < rules["min_distinct_approvers"]:
            missing.append(f"{rules['min_distinct_approvers']} distinct approvers")
    return missing
