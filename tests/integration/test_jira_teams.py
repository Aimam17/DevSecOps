"""Jira and Teams clients over real HTTP against a local stand-in server."""
import base64

from pipeline_kit import teams
from pipeline_kit.findings import Finding
from pipeline_kit.jira import JiraClient, sync


def _finding(rule="CVE-2099-1111", sev="critical"):
    return Finding(tool="trivy", rule_id=rule, severity=sev, title="openssl overflow", component="openssl",
                   location="Dockerfile", category="vulnerability", fix="upgrade to 3.5.1")


def test_sync_creates_then_deduplicates(mock_http):
    url, routes, calls = mock_http
    store = {}

    def search(path, _):
        fp = next((k for k in store if f"fp-{k}" in path.replace("%22", '"').replace("%2D", "-")), None)
        return 200, {"issues": [{"key": store[fp]}] if fp else []}

    def create(_, body):
        fp = next(lbl[3:] for lbl in body["fields"]["labels"] if lbl.startswith("fp-"))
        store[fp] = f"SEC-{len(store) + 1}"
        return 201, {"key": store[fp]}

    routes[("GET", "/rest/api/3/search/jql")] = search
    routes[("POST", "/rest/api/3/issue/")] = lambda p, b: (201, {"id": "1"})  # comments
    routes[("POST", "/rest/api/3/issue")] = create

    client = JiraClient(url=url, user="bot@example.com", token="t")  # noqa: S106 - test token
    ctx = {"repository": "Aimam17/DevSecOps", "sha": "abc123", "branch": "qa", "pipeline_url": "https://ci/1"}
    sla = {"critical": 7, "high": 30}

    first = sync(client, "SEC", [_finding(), _finding()], ctx, sla)
    assert [r["action"] for r in first] == ["created"]  # duplicate fingerprint in one run collapses

    second = sync(client, "SEC", [_finding()], ctx, sla)
    assert second[0]["action"] == "updated" and second[0]["key"] == first[0]["key"]

    created = next(c for c in calls if c["method"] == "POST" and c["path"] == "/rest/api/3/issue")
    fields = created["body"]["fields"]
    assert fields["project"]["key"] == "SEC" and "sev-critical" in fields["labels"] and fields["duedate"]
    text = str(fields["description"])
    for required in ("Repository", "Commit", "Vulnerability", "Severity", "Component", "Remediation", "SLA", "Pipeline"):
        assert required in text
    assert created["auth"] == "Basic " + base64.b64encode(b"bot@example.com:t").decode()


def test_ticket_closed_check(mock_http):
    url, routes, _ = mock_http
    routes[("GET", "/rest/api/3/issue/SEC-1")] = lambda p, b: (200, {"fields": {"status": {"statusCategory": {"key": "done"}}}})
    routes[("GET", "/rest/api/3/issue/SEC-2")] = lambda p, b: (200, {"fields": {"status": {"statusCategory": {"key": "indeterminate"}}}})
    c = JiraClient(url=url, user="u", token="t")  # noqa: S106
    assert c.is_closed("SEC-1") and not c.is_closed("SEC-2")


def test_teams_card_is_posted(mock_http):
    url, routes, calls = mock_http
    routes[("POST", "/webhook")] = lambda p, b: (200, {})
    res = teams.send("security-alert", webhook_url=f"{url}/webhook", branch="dev", summary='1 critical "openssl"',
                     pipeline_url="https://ci/1", project="sample-api", severity="critical", count="1")
    assert res["sent"] and res["status"] == 200
    body = calls[-1]["body"]
    assert body["attachments"][0]["contentType"] == "application/vnd.microsoft.card.adaptive"
    assert '1 critical \\"openssl\\"' in str(body) or '1 critical "openssl"' in str(body)


def test_every_card_template_renders():
    from pathlib import Path

    for tpl in sorted((Path(teams.__file__).resolve().parents[2] / "integrations" / "teams").glob("*.json")):
        card = teams.render(tpl.stem, branch="b", summary="s", pipeline_url="u", project="p")
        assert card["attachments"][0]["content"]["type"] == "AdaptiveCard", tpl.name
