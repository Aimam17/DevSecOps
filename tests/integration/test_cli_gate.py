"""The CLI exactly as the pipelines call it, against real scanner output formats."""
import json


def test_critical_blocks_dev_and_writes_reports(kit, fixtures, tmp_path):
    out, tickets = tmp_path / "gate.json", tmp_path / "tickets.json"
    r = kit("gate", "--branch", "dev", "--results", str(fixtures / "trivy-critical.json"),
            str(fixtures / "checkov-medium.json"), "--out", str(out), "--ticket-out", str(tickets))
    assert r.returncode == 1, r.stdout + r.stderr
    res = json.loads(out.read_text())
    assert res["blocked"] and res["outcome"] == "new_critical_vulnerabilities"
    assert any(f["rule_id"] == "CVE-2099-1111" for f in res["blocking"])
    assert "BLOCKED" in r.stdout


def test_clean_results_pass(kit, fixtures):
    r = kit("gate", "--branch", "qa", "--results", str(fixtures / "trivy-clean.json"), str(fixtures / "zap-low.json"))
    assert r.returncode == 0, r.stdout


def test_baseline_makes_existing_criticals_non_blocking_on_dev(kit, fixtures, tmp_path):
    base = tmp_path / "baseline.json"
    assert kit("baseline", "--results", str(fixtures / "trivy-critical.json"), "--out", str(base)).returncode == 0
    r = kit("gate", "--branch", "dev", "--results", str(fixtures / "trivy-critical.json"), "--baseline", str(base))
    assert r.returncode == 0, r.stdout


def test_baseline_never_hides_secrets(kit, fixtures, tmp_path):
    base = tmp_path / "baseline.json"
    kit("baseline", "--results", str(fixtures / "gitleaks-secret.json"), "--out", str(base))
    r = kit("gate", "--branch", "predev", "--results", str(fixtures / "gitleaks-secret.json"), "--baseline", str(base))
    assert r.returncode == 1


def test_main_blocks_on_high(kit, fixtures, tmp_path):
    out = tmp_path / "g.json"
    r = kit("gate", "--branch", "main", "--results", str(fixtures / "semgrep-critical.sarif"), "--out", str(out))
    assert r.returncode == 1


def test_branch_and_commit_policy(kit, tmp_path):
    assert kit("check-branch", "feature/PROJ-123-add-payments").returncode == 0
    assert kit("check-branch", "my-random-branch").returncode == 1
    msg = tmp_path / "msg"
    msg.write_text("feat(api): add refunds PROJ-42\n")
    assert kit("check-commits", "--file", str(msg)).returncode == 0
    msg.write_text("updated stuff\n")
    assert kit("check-commits", "--file", str(msg)).returncode == 1


def test_exceptions_file_in_repo_is_valid(kit):
    r = kit("validate-exceptions")
    assert r.returncode == 0, r.stdout


def test_approvals_command(kit, tmp_path):
    f = tmp_path / "approvals.json"
    f.write_text(json.dumps([{"user": "rm", "roles": ["release-manager"], "sha": "abc"},
                             {"user": "owner", "roles": ["codeowners"], "sha": "abc"}]))
    assert kit("approvals", "--gate", "production", "--file", str(f), "--head-sha", "abc", "--author", "dev").returncode == 0
    # approvals on an older commit are stale and do not count
    assert kit("approvals", "--gate", "production", "--file", str(f), "--head-sha", "def", "--author", "dev").returncode == 2
    # the author cannot approve their own change
    assert kit("approvals", "--gate", "production", "--file", str(f), "--head-sha", "abc", "--author", "rm").returncode == 2
