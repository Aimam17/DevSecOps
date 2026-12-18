import json
import os
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "security" / "test-fixtures"


def run_kit(*args: str, cwd: Path | None = None, env: dict | None = None) -> subprocess.CompletedProcess:
    """Run the real CLI as CI does: python -m pipeline_kit ..."""
    e = {**os.environ, "PYTHONPATH": str(ROOT / "scripts"), **(env or {})}
    e.pop("GITHUB_STEP_SUMMARY", None)
    return subprocess.run([sys.executable, "-m", "pipeline_kit", *args], capture_output=True, text=True,
                          cwd=cwd or ROOT, env=e, timeout=60)


@pytest.fixture
def kit():
    return run_kit


@pytest.fixture
def fixtures():
    return FIXTURES


class _Recorder(BaseHTTPRequestHandler):
    routes: dict = {}
    calls: list = []

    def _handle(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = json.loads(self.rfile.read(length)) if length else None
        self.calls.append({"method": self.command, "path": self.path, "body": body,
                           "auth": self.headers.get("Authorization")})
        for (method, prefix), responder in self.routes.items():
            if method == self.command and self.path.startswith(prefix):
                status, payload = responder(self.path, body)
                break
        else:
            status, payload = 404, {"error": "no route"}
        data = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    do_GET = do_POST = do_PUT = _handle

    def log_message(self, *a):  # keep test output clean
        pass


@pytest.fixture
def mock_http(monkeypatch):
    """A local HTTP server standing in for Jira / Teams. Yields (base_url, routes, calls)."""
    monkeypatch.setenv("NO_PROXY", "127.0.0.1,localhost")
    monkeypatch.setenv("no_proxy", "127.0.0.1,localhost")
    handler = type("H", (_Recorder,), {"routes": {}, "calls": []})
    srv = HTTPServer(("127.0.0.1", 0), handler)
    t = threading.Thread(target=srv.serve_forever, daemon=True)
    t.start()
    yield f"http://127.0.0.1:{srv.server_port}", handler.routes, handler.calls
    srv.shutdown()
