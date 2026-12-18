"""Microsoft Teams notifications through a Teams Workflows webhook (Adaptive Cards).

The webhook URL comes from Vault (secret/ci/teams) via the pipeline's short-lived token and is passed in
TEAMS_WEBHOOK_URL. It is never stored in the repository. Templates live in integrations/teams/*.json.
"""

from __future__ import annotations

import json
import os
import string
import urllib.request
from pathlib import Path

TEMPLATES = Path(__file__).resolve().parents[2] / "integrations/teams"


def render(template: str, **values) -> dict:
    """Fill a card template. Values are JSON-escaped so they cannot break the card structure."""
    raw = (TEMPLATES / f"{template}.json").read_text(encoding="utf-8")
    safe = {k: json.dumps(str(v))[1:-1] for k, v in values.items()}
    card = json.loads(string.Template(raw).safe_substitute(safe))
    return {"type": "message", "attachments": [{"contentType": "application/vnd.microsoft.card.adaptive",
                                                "contentUrl": None, "content": card}]}


def send(template: str, webhook_url: str | None = None, dry_run: bool = False, **values) -> dict:
    payload = render(template, **values)
    url = webhook_url or os.environ.get("TEAMS_WEBHOOK_URL")
    if dry_run or not url:
        print(json.dumps(payload, indent=2))
        return {"sent": False, "payload": payload}
    req = urllib.request.Request(url, data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=20) as resp:  # noqa: S310 - URL comes from Vault, https only
        return {"sent": True, "status": resp.status}
