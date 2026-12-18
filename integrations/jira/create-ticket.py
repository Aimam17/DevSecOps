#!/usr/bin/env python3
"""Jira automation wrapper. Creates tickets for new findings and comments on existing ones; findings are
deduplicated by fingerprint label, so create, update and deduplicate are the same idempotent sync:

    create-ticket.py --findings tickets.json --project SEC --branch qa [--dry-run]
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from pipeline_kit.cli import main  # noqa: E402

main(["tickets", *sys.argv[1:]])
