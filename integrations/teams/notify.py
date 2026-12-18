#!/usr/bin/env python3
"""Send a Teams Adaptive Card:  notify.py <template> key=value ... [--dry-run]

Templates: security-alert, pipeline-failure, qa-pipeline-alert, mr-error-alert, release-status, release-failed,
drift-detected, vault-unavailable. TEAMS_WEBHOOK_URL comes from Vault (kv/shared/notifications); never commit it.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from pipeline_kit.cli import main  # noqa: E402

main(["notify", *sys.argv[1:]])
