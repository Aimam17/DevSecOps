"""Guards that keep the repository itself compliant with the framework's own rules."""
import re
import subprocess
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
SKIP_DIRS = {".git", "node_modules", ".terraform", "__pycache__", ".venv", ".pytest_cache", ".ruff_cache"}
FIXTURES = ROOT / "security" / "test-fixtures"

SECRET_PATTERNS = {
    "aws access key": re.compile(r"\b(AKIA|ASIA)[0-9A-Z]{16}\b"),
    "private key": re.compile(r"-----BEGIN (RSA |EC |OPENSSH |)PRIVATE KEY-----"),
    "github token": re.compile(r"\bgh[pousr]_[A-Za-z0-9]{36,}\b"),
    "gitlab token": re.compile(r"\bglpat-[A-Za-z0-9_-]{20,}\b"),
    "slack/teams webhook": re.compile(r"https://[a-z0-9.-]*(webhook\.office\.com|hooks\.slack\.com)/[^\s\"']+"),
    "datadog key": re.compile(r"(?i)dd_api_key\s*[:=]\s*['\"]?[0-9a-f]{32}\b"),
    "vault root token": re.compile(r"\bhvs\.[A-Za-z0-9]{24,}\b"),
}


def tracked_files():
    try:
        out = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
        files = [ROOT / p for p in out.splitlines()]
    except (subprocess.CalledProcessError, FileNotFoundError):
        files = [p for p in ROOT.rglob("*") if p.is_file()]
    return [f for f in files if f.is_file() and not (set(f.relative_to(ROOT).parts) & SKIP_DIRS)]


def text_files():
    for f in tracked_files():
        if f.suffix.lower() in {".pdf", ".png", ".jpg", ".gz", ".zip"}:
            continue
        try:
            yield f, f.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue


def test_no_credentials_committed():
    hits = []
    for f, text in text_files():
        if FIXTURES in f.parents:
            continue  # deliberately fake findings for gate tests
        for name, rx in SECRET_PATTERNS.items():
            if rx.search(text):
                hits.append(f"{f.relative_to(ROOT)}: {name}")
    assert not hits, hits


def test_no_state_or_key_files():
    banned = re.compile(r"(\.tfstate(\.backup)?|\.pem|\.key|\.p12|\.pfx|id_rsa|\.env)$")
    bad = [str(f.relative_to(ROOT)) for f in tracked_files() if banned.search(f.name) and f.name != ".env.example"]
    assert not bad, bad


def test_dockerfiles_pin_and_drop_root():
    for df in ROOT.glob("docker/**/Dockerfile"):
        text = df.read_text()
        froms = re.findall(r"^FROM\s+(\S+)", text, re.M)
        assert froms, df
        for image in froms:
            if image.lower() in {"scratch"} or "${" in image:
                continue
            assert ":" in image and not image.endswith(":latest"), f"{df}: unpinned base image {image}"
        assert re.search(r"^USER\s+(?!root\b|0\b)\S+", text, re.M), f"{df}: must switch to a non-root USER"


def _docs(path):
    with open(path) as fh:
        return [d for d in yaml.safe_load_all(fh) if isinstance(d, dict)]


def test_workflows_use_least_privilege_and_pinned_actions():
    for wf in (ROOT / ".github" / "workflows").glob("*.yml"):
        doc = yaml.safe_load(wf.read_text())
        assert "permissions" in doc, f"{wf.name}: top-level permissions block required"
        for job_name, job in (doc.get("jobs") or {}).items():
            for step in job.get("steps", []) or []:
                uses = step.get("uses", "")
                if uses and not uses.startswith(("./", "docker://")):
                    assert "@" in uses and not uses.endswith(("@main", "@master")), f"{wf.name}/{job_name}: {uses} must be pinned"


def test_no_plaintext_secrets_in_ci_variables():
    gl = ROOT / ".gitlab-ci.yml"
    files = [gl, *(ROOT / ".gitlab").rglob("*.yml"), *(ROOT / ".github").rglob("*.yml")]
    rx = re.compile(r"(?i)^\s*[A-Z_]*(TOKEN|PASSWORD|SECRET|API_KEY)[A-Z_]*\s*:\s*['\"]?[A-Za-z0-9/+=_-]{12,}['\"]?\s*$", re.M)
    bad = [str(f.relative_to(ROOT)) for f in files if f.exists() and rx.search(f.read_text())]
    assert not bad, bad
