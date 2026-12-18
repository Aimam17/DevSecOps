"""Walk the GitLab pipeline diagram end to end with the CLI the pipelines run, one scenario per path."""
import json


def gate(kit, tmp_path, branch, *fixtures_):
    out = tmp_path / f"gate-{branch}.json"
    kit("gate", "--branch", branch, "--results", *map(str, fixtures_), "--out", str(out), "--ticket-out", str(tmp_path / f"t-{branch}.json"))
    return str(out)


def promote(kit, stage, *args):
    r = kit("promote", "--stage", stage, *args)
    return r.returncode, json.loads(r.stdout)


def test_happy_path_predev_to_production(kit, fixtures, tmp_path):
    clean = fixtures / "trivy-clean.json"
    code, o = promote(kit, "predev-to-dev", "--gate", gate(kit, tmp_path, "predev", clean))
    assert code == 0 and o["next_branch"] == "dev"                      # No critical -> Dev
    code, o = promote(kit, "dev-to-qa", "--gate", gate(kit, tmp_path, "dev", clean), "--pipeline-ok", "true")
    assert code == 0 and o["next_branch"] == "qa"                       # Auto deploy -> QA
    code, o = promote(kit, "qa", "--gate", gate(kit, tmp_path, "qa", clean), "--tests-passed", "true", "--mr-created", "true")
    assert code == 0                                                     # QA success, ticket closed -> release prep
    code, o = promote(kit, "release", "--gate", gate(kit, tmp_path, "main", clean), "--deploy-ok", "true")
    assert code == 0 and o["action"] == "release" and "release-status" in o["alerts"]


def test_new_critical_waits_for_dev_lead_then_returns_to_predev(kit, fixtures, tmp_path):
    g = gate(kit, tmp_path, "predev", fixtures / "trivy-critical.json")
    code, o = promote(kit, "predev-to-dev", "--gate", g)
    assert code == 2 and "dev-lead" in json.dumps(o["approvals_required"]).lower()   # manual gate
    code, o = promote(kit, "predev-to-dev", "--gate", g, "--dev-lead-approved", "false")
    assert code == 1 and o["next_branch"] == "predev"                                  # No -> back to Predev
    code, o = promote(kit, "predev-to-dev", "--gate", g, "--dev-lead-approved", "true")
    assert code == 0 and o["next_branch"] == "dev"                                     # Yes -> Dev


def test_qa_failures_alert(kit, fixtures, tmp_path):
    clean = gate(kit, tmp_path, "qa", fixtures / "trivy-clean.json")
    code, o = promote(kit, "qa", "--gate", clean, "--tests-passed", "false")
    assert code == 1 and "qa-pipeline-alert" in o["alerts"]
    code, o = promote(kit, "qa", "--gate", clean, "--mr-created", "false")
    assert code == 1 and "mr-error-alert" in o["alerts"]


def test_open_ticket_needs_leadership_and_security(kit, fixtures, tmp_path):
    clean = gate(kit, tmp_path, "qa", fixtures / "trivy-clean.json")
    code, o = promote(kit, "qa", "--gate", clean, "--tests-passed", "true", "--open-critical-tickets", "1")
    assert code == 2 and set(o["approvals_required"]) >= {"leadership", "security"}


def test_release_failure_alerts(kit, fixtures, tmp_path):
    code, o = promote(kit, "release", "--gate", gate(kit, tmp_path, "main", fixtures / "trivy-clean.json"), "--deploy-ok", "false")
    assert code == 1 and "release-failed" in o["alerts"]


def test_leaked_secret_cannot_be_approved_through(kit, fixtures, tmp_path):
    g = gate(kit, tmp_path, "main", fixtures / "gitleaks-secret.json")
    code, o = promote(kit, "release", "--gate", g, "--approved", "true")
    assert code == 1


def test_leaked_secret_cannot_be_approved_at_qa(kit, fixtures, tmp_path):
    g = gate(kit, tmp_path, "qa", fixtures / "gitleaks-secret.json")
    code, o = promote(kit, "qa", "--gate", g, "--tests-passed", "true", "--approved", "true")
    assert code == 1 and "security-alert" in o["alerts"]
