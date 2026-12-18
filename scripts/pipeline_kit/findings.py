"""Normalize scanner output into one Finding shape.

Supported: SARIF 2.1.0 (Semgrep, SonarQube export, Gitleaks, Checkov, Trivy, Kubescape), Trivy JSON,
Gitleaks JSON, Checkov JSON and OWASP ZAP JSON. Each finding gets a stable fingerprint so the gate can tell
*new* findings from ones already present on the target branch, and Jira can deduplicate tickets.
"""

from __future__ import annotations

import hashlib
import json
from dataclasses import asdict, dataclass, field
from pathlib import Path

SEVERITIES = ["info", "low", "medium", "high", "critical"]
_SARIF_LEVEL = {"error": "high", "warning": "medium", "note": "low", "none": "info"}


@dataclass
class Finding:
    tool: str
    rule_id: str  # CVE / rule / secret type
    severity: str  # info | low | medium | high | critical
    title: str
    component: str = ""  # package, file or resource
    location: str = ""  # path[:line]
    category: str = "vulnerability"  # vulnerability | secret | iac | code | dast | license
    fix: str = ""
    extra: dict = field(default_factory=dict)

    @property
    def fingerprint(self) -> str:
        # Line numbers move; rule + component + path do not.
        path = self.location.split(":")[0]
        return hashlib.sha256(f"{self.tool}|{self.rule_id}|{self.component}|{path}".encode()).hexdigest()[:16]

    @property
    def rank(self) -> int:
        return SEVERITIES.index(self.severity)

    def as_dict(self) -> dict:
        return {**asdict(self), "fingerprint": self.fingerprint}


def _sev(value: str | None, default: str = "medium") -> str:
    v = (value or "").strip().lower()
    aliases = {"moderate": "medium", "informational": "info", "negligible": "info", "unknown": default,
               "blocker": "critical", "major": "high", "minor": "low"}
    v = aliases.get(v, v)
    return v if v in SEVERITIES else default


def _cvss_to_sev(score: float) -> str:
    return "critical" if score >= 9 else "high" if score >= 7 else "medium" if score >= 4 else "low" if score > 0 else "info"


def parse_sarif(doc: dict) -> list[Finding]:
    out = []
    for run in doc.get("runs", []):
        tool = run.get("tool", {}).get("driver", {}).get("name", "sarif").lower()
        rules = {r.get("id"): r for r in run.get("tool", {}).get("driver", {}).get("rules", [])}
        for res in run.get("results", []):
            rule = rules.get(res.get("ruleId"), {})
            props = {**rule.get("properties", {}), **res.get("properties", {})}
            sev = None
            if "security-severity" in props:  # GitHub convention: CVSS-like score
                try:
                    sev = _cvss_to_sev(float(props["security-severity"]))
                except ValueError:
                    sev = None
            sev = sev or _sev(props.get("severity") or props.get("problem.severity"),
                              _SARIF_LEVEL.get(res.get("level") or rule.get("defaultConfiguration", {}).get("level", "warning"),
                                               "medium"))
            loc = (res.get("locations") or [{}])[0].get("physicalLocation", {})
            path = loc.get("artifactLocation", {}).get("uri", "")
            line = loc.get("region", {}).get("startLine")
            category = "secret" if tool in ("gitleaks", "trufflehog") else "iac" if tool in ("checkov", "kics", "tfsec") \
                else "code" if tool in ("semgrep", "sonarqube", "codeql") else "vulnerability"
            if category == "secret":
                sev = "critical"  # an exposed credential is always critical
            out.append(Finding(tool, res.get("ruleId", "unknown"), sev,
                               (res.get("message", {}).get("text") or rule.get("shortDescription", {}).get("text", ""))[:300],
                               component=path, location=f"{path}:{line}" if line else path, category=category))
    return out


def parse_trivy(doc: dict) -> list[Finding]:
    out = []
    for r in doc.get("Results", []):
        target = r.get("Target", "")
        for v in r.get("Vulnerabilities") or []:
            out.append(Finding("trivy", v["VulnerabilityID"], _sev(v.get("Severity")), v.get("Title") or v["VulnerabilityID"],
                               component=f"{v.get('PkgName')}@{v.get('InstalledVersion')}", location=target,
                               fix=v.get("FixedVersion", "") or "", extra={"url": v.get("PrimaryURL", "")}))
        for m in r.get("Misconfigurations") or []:
            out.append(Finding("trivy", m.get("ID") or m.get("AVDID", "misconfig"), _sev(m.get("Severity")), m.get("Title", ""),
                               component=target, location=target, category="iac", fix=m.get("Resolution", "")))
        for s in r.get("Secrets") or []:
            out.append(Finding("trivy", s.get("RuleID", "secret"), "critical", s.get("Title", "secret"), component=target,
                               location=f"{target}:{s.get('StartLine', '')}", category="secret"))
    return out


def parse_gitleaks(doc: list) -> list[Finding]:
    return [Finding("gitleaks", f.get("RuleID", "secret"), "critical", f.get("Description", "secret detected"),
                    component=f.get("File", ""), location=f"{f.get('File', '')}:{f.get('StartLine', '')}", category="secret",
                    extra={"commit": f.get("Commit", "")}) for f in doc]


def parse_checkov(doc: dict | list) -> list[Finding]:
    reports = doc if isinstance(doc, list) else [doc]
    out = []
    for rep in reports:
        for c in rep.get("results", {}).get("failed_checks", []):
            out.append(Finding("checkov", c["check_id"], _sev(c.get("severity"), "medium"), c.get("check_name", ""),
                               component=c.get("resource", ""),
                               location=f"{c.get('file_path', '')}:{(c.get('file_line_range') or [''])[0]}",
                               category="iac", fix=c.get("guideline") or ""))
    return out


def parse_zap(doc: dict) -> list[Finding]:
    riskmap = {"3": "high", "2": "medium", "1": "low", "0": "info"}
    out = []
    for site in doc.get("site", []):
        for a in site.get("alerts", []):
            out.append(Finding("zap", str(a.get("pluginid")), riskmap.get(str(a.get("riskcode")), "medium"), a.get("name", ""),
                               component=site.get("@name", ""), location=(a.get("instances") or [{}])[0].get("uri", ""),
                               category="dast", fix=a.get("solution", "")[:300]))
    return out


def load(path: str | Path) -> list[Finding]:
    """Detect the format from the content and parse it."""
    text = Path(path).read_text(encoding="utf-8")
    if not text.strip():
        return []
    doc = json.loads(text)
    first = doc[0] if isinstance(doc, list) and doc else {}
    if isinstance(doc, dict) and "runs" in doc:
        return parse_sarif(doc)
    if isinstance(doc, dict) and "Results" in doc:
        return parse_trivy(doc)
    if isinstance(doc, dict) and "site" in doc:
        return parse_zap(doc)
    if isinstance(doc, list) and (not doc or "RuleID" in first):
        return parse_gitleaks(doc)
    if (isinstance(doc, dict) and "check_type" in doc) or "check_type" in first:
        return parse_checkov(doc)
    raise ValueError(f"unrecognized scanner output: {path}")


def load_many(paths) -> list[Finding]:
    out = []
    for p in paths:
        if Path(p).exists():
            out += load(p)
    return out
