"""Pipeline logic: scanners, the security gate, every edge of the pipeline diagram, approvals and naming.

Includes deliberately failing inputs (framework section 17): a critical CVE, a leaked secret, a SQL
injection, expired and self-approved exceptions, stale approvals. Each must be blocked.
"""

from datetime import date
from pathlib import Path

import pytest
from pipeline_kit import findings as fnd
from pipeline_kit import gate as gt
from pipeline_kit import governance, promotion, teams
from pipeline_kit.gate import Exception_

FX = Path(__file__).resolve().parents[2] / "security/test-fixtures"


def load(*names):
    return fnd.load_many([FX / n for n in names])


# ------------------------------------------------------------------ parsers
def test_parsers_normalize_every_format():
    t = load("trivy-critical.json")
    assert [(f.rule_id, f.severity) for f in t] == [("CVE-2099-1111", "critical"), ("CVE-2099-2222", "high"),
                                                    ("CVE-2099-3333", "low")]
    assert t[0].component == "openssl@3.0.11" and t[0].fix == "3.0.14"
    (s,) = load("gitleaks-secret.json")
    assert s.category == "secret" and s.severity == "critical" and "REDACTED" not in s.as_dict().values()
    (sq,) = load("semgrep-critical.sarif")
    assert sq.severity == "critical" and sq.category == "code" and sq.location.endswith("db.py:42")
    (ck,) = load("checkov-medium.json")
    assert ck.category == "iac" and ck.severity == "medium"
    (z,) = load("zap-low.json")
    assert z.category == "dast" and z.severity == "low"


def test_fingerprint_ignores_line_moves():
    a = fnd.Finding("semgrep", "r1", "high", "t", component="a.py", location="a.py:10")
    b = fnd.Finding("semgrep", "r1", "high", "t", component="a.py", location="a.py:99")
    assert a.fingerprint == b.fingerprint


# ------------------------------------------------------------------ gate
def test_clean_scan_passes_every_branch():
    for branch in ("predev", "dev", "qa", "main"):
        assert not gt.evaluate(load("trivy-clean.json"), branch, exceptions=[]).blocked


def test_critical_cve_blocks_and_is_ticketed_on_qa():
    r = gt.evaluate(load("trivy-critical.json"), "qa", exceptions=[])
    assert r.blocked and r.outcome == "new_critical_vulnerabilities"
    assert [f.rule_id for f in r.new_critical] == ["CVE-2099-1111"]
    assert {f.rule_id for f in r.to_ticket} == {"CVE-2099-1111", "CVE-2099-2222"}   # high and above


def test_release_branch_also_blocks_highs():
    r = gt.evaluate(load("trivy-critical.json"), "release/v1.2.0", exceptions=[])
    assert {f.rule_id for f in r.blocking} == {"CVE-2099-1111", "CVE-2099-2222"}


def test_only_new_criticals_block_on_predev():
    findings = load("trivy-critical.json")
    baseline = {f.fingerprint for f in findings}                    # already on the target branch
    assert not gt.evaluate(findings, "predev", baseline=baseline, exceptions=[]).blocked
    assert gt.evaluate(findings, "predev", baseline=set(), exceptions=[]).blocked


def test_secret_blocks_even_on_a_feature_branch_and_cannot_be_excepted():
    secret = load("gitleaks-secret.json")
    assert gt.evaluate(secret, "feature/PROJ-1-x", exceptions=[]).blocked
    exc = Exception_("EXC-9", "aws-access-token", None, [], date(2099, 1, 1))
    assert gt.evaluate(secret, "qa", exceptions=[exc]).blocked                    # non-exceptionable


def test_valid_exception_waives_until_it_expires():
    crit = load("trivy-critical.json")
    exc = Exception_("EXC-1", "CVE-2099-1111", "openssl@3.0.11", ["applications/sample-api"], date(2026, 12, 31))
    ok = gt.evaluate(crit, "qa", project="applications/sample-api", exceptions=[exc], today=date(2026, 12, 20))
    assert not ok.blocked and ok.excepted[0][1] == "EXC-1"
    expired = gt.evaluate(crit, "qa", project="applications/sample-api", exceptions=[exc], today=date(2027, 1, 2))
    assert expired.blocked
    other_project = gt.evaluate(crit, "qa", project="applications/other", exceptions=[exc], today=date(2026, 12, 20))
    assert other_project.blocked


def test_exceptions_file_validation(tmp_path):
    assert gt.validate_exceptions() == []                                          # the committed example is valid
    bad = tmp_path / "exc.yaml"
    bad.write_text("""exceptions:
  - id: EXC-2
    finding: CVE-1
    scope: [a]
    justification: x
    compensating_controls: [y]
    approved_by: {security: same@x.com, risk_owner: same@x.com}
    jira: SEC-1
    created: 2026-01-01
    expires: 2026-06-30
    remediation_deadline: 2026-06-30
    category: secret
""")
    problems = gt.validate_exceptions(bad)
    assert any("different people" in p for p in problems)
    assert any("90 days" in p for p in problems)
    assert any("cannot be excepted" in p for p in problems)


# ------------------------------------------------------------------ the pipeline diagram, edge by edge
CLEAN = gt.evaluate(load("trivy-clean.json"), "predev", exceptions=[])
CRIT = gt.evaluate(load("trivy-critical.json"), "predev", exceptions=[])
SECRET = gt.evaluate(load("gitleaks-secret.json"), "predev", exceptions=[])


def test_predev_merge_request_paths():
    assert promotion.predev_to_dev(CLEAN, None).next_branch == "dev"                 # No Critical -> Dev
    waiting = promotion.predev_to_dev(CRIT, None)                                   # New Critical -> Dev-Lead
    assert waiting.action == "await_approval" and waiting.approvals_required == ["dev-lead"]
    assert "security-alert" in waiting.alerts
    yes = promotion.predev_to_dev(CRIT, True)                                       # Yes -> Dev
    assert yes.next_branch == "dev" and yes.tickets
    no = promotion.predev_to_dev(CRIT, False)                                       # No -> back to Predev
    assert no.action == "return_to_source" and no.next_branch == "predev"
    assert promotion.predev_to_dev(SECRET, True).action == "return_to_source"      # secrets are never approved through


def test_dev_auto_deploys_to_qa_only_when_green():
    assert promotion.dev_to_qa(True, CLEAN).next_branch == "qa"
    assert promotion.dev_to_qa(False, CLEAN).alerts == ["pipeline-failure"]
    assert promotion.dev_to_qa(True, CRIT).action == "block"


def test_qa_pipeline_paths():
    assert promotion.qa_pipeline(True, CLEAN, False, 0).alerts == ["mr-error-alert"]           # MR Error Alert
    assert promotion.qa_pipeline(False, CLEAN, True, 0).alerts == ["qa-pipeline-alert"]         # Test Failed
    rel = promotion.qa_pipeline(True, CLEAN, True, 0)                                           # ticket closed -> release prep
    assert rel.action == "release" and "Release Repos" in rel.edge
    open_ticket = promotion.qa_pipeline(True, CLEAN, True, 1)                                   # not closed -> approvals
    assert open_ticket.approvals_required == ["leadership", "security"]
    assert promotion.qa_pipeline(True, CLEAN, True, 1, True).action == "release"
    assert promotion.qa_pipeline(True, CLEAN, True, 1, False).action == "block"


def test_release_pipeline_paths():
    assert promotion.release(CLEAN, None).action == "merge"                                    # -> Merge -> Bulk Deploy
    assert promotion.release(CRIT, None).approvals_required == ["leadership", "security"]
    assert promotion.release(CRIT, False).next_branch == "qa"
    assert promotion.release(CLEAN, None, deploy_ok=False).alerts == ["release-failed"]       # Release Failed -> Alert
    done = promotion.release(CLEAN, None, deploy_ok=True)
    assert done.action == "release" and done.next_branch == "main"


def test_hotfix_needs_emergency_approval_and_never_carries_secrets():
    assert promotion.hotfix(CLEAN, None).approvals_required == ["emergency-approver"]
    assert promotion.hotfix(CLEAN, True).next_branch == "main"
    assert promotion.hotfix(SECRET, True).action == "block"


# ------------------------------------------------------------------ governance
@pytest.mark.parametrize("name,ok", [
    ("feature/PROJ-123-add-vault-integration", True), ("bugfix/PROJ-124-fix-pipeline", True),
    ("security/PROJ-125-remediate-cve", True), ("release/v1.2.0", True), ("hotfix/PROJ-126-production-fix", True),
    ("main", True), ("qa", True), ("my-branch", False), ("feature/add-stuff", False), ("release/1.2", False),
])
def test_branch_naming(name, ok):
    assert (governance.check_branch(name) is None) == ok


@pytest.mark.parametrize("msg,ok", [
    ("feat(vault): PROJ-123 add GitLab JWT auth role", True), ("docs: fix typo in runbook", True),
    ("fix: handle empty SARIF", False), ("updated stuff", False), ("Merge branch 'qa' into main", True),
])
def test_commit_policy(msg, ok):
    assert (governance.check_commit(msg) is None) == ok


def test_approvals_reset_on_new_commits_and_must_be_independent():
    A = governance.Approval
    assert governance.check_approvals("dev", [A("lead", ["dev-lead"], "sha2")], head_sha="sha2", author="dev") == []
    assert governance.check_approvals("dev", [A("lead", ["dev-lead"], "sha1")], head_sha="sha2", author="dev") == ["dev-lead"]
    assert governance.check_approvals("dev", [A("dev", ["dev-lead"], "sha2")], head_sha="sha2", author="dev") == ["dev-lead"]
    one_person = [A("x", ["release-manager", "codeowners"], "s")]
    assert governance.check_approvals("production", one_person, head_sha="s", author="dev") == ["2 distinct approvers"]
    two = [A("x", ["release-manager"], "s"), A("y", ["codeowners"], "s")]
    assert governance.check_approvals("production", two, head_sha="s", author="dev") == []


# ------------------------------------------------------------------ notifications
def test_teams_card_escapes_values():
    payload = teams.render("security-alert", summary='2 "critical" findings', repository="acme/pay", branch="qa",
                           environment="aws-prod", tool="trivy", findings="2", jira="SEC-1042",
                           required_action="remediate, rescan, approve", pipeline_url="https://ci/1")
    card = payload["attachments"][0]["content"]
    assert card["type"] == "AdaptiveCard" and card["body"][1]["text"] == '2 "critical" findings'


def test_classify_maps_transitions_to_policy_and_stage():
    from pipeline_kit.cli import classify

    assert classify("dev", "predev") == ("predev", "predev-to-dev")
    assert classify("dev", "feature/PROJ-1-x") == ("predev", "predev-to-dev")
    assert classify("qa", "dev") == ("qa", "dev-to-qa")
    assert classify("main", "qa") == ("main", "release")
    assert classify("main", "hotfix/PROJ-9-fix") == ("hotfix", "hotfix")
    assert classify("predev", "feature/PROJ-1-x") == ("feature", "predev")
    assert classify("", "main") == ("main", "main")
    assert classify("", "feature/PROJ-1-x") == ("feature", "predev")


def test_unfixed_vulnerabilities_are_tracked_not_blocking():
    from pipeline_kit.findings import Finding
    from pipeline_kit.gate import evaluate, load_policy

    unfixed = Finding("trivy", "CVE-2099-7777", "high", "no fix", component="libfoo@1", location="img")
    fixable = Finding("trivy", "CVE-2099-8888", "high", "fix", component="libbar@1", location="img", fix="1.2")
    res = evaluate([unfixed, fixable], "main", exceptions=[])
    assert [f.rule_id for f in res.blocking] == ["CVE-2099-8888"]
    assert res.unfixed == [unfixed] and unfixed in res.to_ticket
    strict = {**load_policy(), "block_unfixed_vulnerabilities": True}
    assert len(evaluate([unfixed], "main", exceptions=[], policy=strict).blocking) == 1
