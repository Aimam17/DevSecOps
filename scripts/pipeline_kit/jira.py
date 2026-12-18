"""Jira Cloud automation (REST API v3): create, update, validate and deduplicate security tickets.

Each ticket carries the fields the framework requires: repository, commit SHA, vulnerability ID, severity,
component, remediation, owner, SLA and pipeline link. Findings are deduplicated by a label holding the
finding fingerprint, so re-running a pipeline updates the existing ticket instead of opening a new one.
Credentials (JIRA_URL, JIRA_USER, JIRA_TOKEN) come from Vault at runtime.
"""

from __future__ import annotations

import base64
import json
import os
import urllib.parse
import urllib.request
from datetime import date, timedelta

from pipeline_kit.findings import Finding


class JiraClient:
    def __init__(self, url: str | None = None, user: str | None = None, token: str | None = None, opener=None):
        self.url = (url or os.environ.get("JIRA_URL", "")).rstrip("/")
        auth = f"{user or os.environ.get('JIRA_USER', '')}:{token or os.environ.get('JIRA_TOKEN', '')}"
        self.headers = {"Authorization": "Basic " + base64.b64encode(auth.encode()).decode(),
                        "Content-Type": "application/json", "Accept": "application/json"}
        self.opener = opener or urllib.request.urlopen

    def _call(self, method: str, path: str, body: dict | None = None) -> dict:
        req = urllib.request.Request(f"{self.url}{path}", method=method, headers=self.headers,
                                     data=json.dumps(body).encode() if body is not None else None)
        with self.opener(req, timeout=30) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}

    def find_by_fingerprint(self, project: str, fingerprint: str) -> dict | None:
        jql = f'project = "{project}" AND labels = "fp-{fingerprint}" ORDER BY created DESC'
        q = urllib.parse.urlencode({"jql": jql, "fields": "status,summary", "maxResults": 1})
        issues = self._call("GET", f"/rest/api/3/search/jql?{q}").get("issues", [])
        return issues[0] if issues else None

    def is_closed(self, key: str) -> bool:
        issue = self._call("GET", f"/rest/api/3/issue/{key}?fields=status")
        return issue["fields"]["status"]["statusCategory"]["key"] == "done"

    def create(self, project: str, finding: Finding, ctx: dict, sla_days: int, issue_type: str = "Bug") -> str:
        body = {"fields": {
            "project": {"key": project},
            "issuetype": {"name": issue_type},
            "summary": f"[{finding.severity.upper()}] {finding.rule_id} in {finding.component or ctx.get('repository')}"[:250],
            "labels": ["security", f"sev-{finding.severity}", f"tool-{finding.tool}", f"fp-{finding.fingerprint}"],
            "duedate": (date.today() + timedelta(days=sla_days)).isoformat(),
            "description": adf(finding, ctx, sla_days),
        }}
        return self._call("POST", "/rest/api/3/issue", body)["key"]

    def comment(self, key: str, text: str) -> None:
        self._call("POST", f"/rest/api/3/issue/{key}/comment",
                   {"body": {"type": "doc", "version": 1, "content": [_p(text)]}})


def _p(text: str) -> dict:
    return {"type": "paragraph", "content": [{"type": "text", "text": text}]}


def adf(f: Finding, ctx: dict, sla_days: int) -> dict:
    rows = [("Repository", ctx.get("repository", "")), ("Commit", ctx.get("sha", "")), ("Branch", ctx.get("branch", "")),
            ("Vulnerability", f.rule_id), ("Severity", f.severity), ("Tool", f.tool), ("Component", f.component),
            ("Location", f.location), ("Remediation", f.fix or "See scanner guidance"), ("Owner", ctx.get("owner", "")),
            ("SLA", f"{sla_days} days"), ("Pipeline", ctx.get("pipeline_url", "")), ("Fingerprint", f.fingerprint)]
    return {"type": "doc", "version": 1, "content": [_p(f.title or f.rule_id)] + [_p(f"{k}: {v}") for k, v in rows]}


def sync(client: JiraClient, project: str, findings: list[Finding], ctx: dict, sla: dict) -> list[dict]:
    """Create tickets for new findings; comment on existing ones (deduplicated by fingerprint)."""
    out, seen = [], set()
    for f in findings:
        if f.fingerprint in seen:
            continue
        seen.add(f.fingerprint)
        existing = client.find_by_fingerprint(project, f.fingerprint)
        if existing:
            client.comment(existing["key"], f"Still present in {ctx.get('branch')} at {ctx.get('sha', '')[:12]}: {ctx.get('pipeline_url', '')}")
            out.append({"key": existing["key"], "fingerprint": f.fingerprint, "action": "updated"})
        else:
            key = client.create(project, f, ctx, sla.get(f.severity, 90))
            out.append({"key": key, "fingerprint": f.fingerprint, "action": "created"})
    return out
