#!/usr/bin/env python3
"""'Has the ticket been closed?' (pipeline diagram).

    validate-ticket.py SEC-1042 SEC-1043                  exit 0 if every listed ticket is Done, 1 otherwise
    validate-ticket.py --findings reports/tickets.json    same, for the tickets of the gate's ticketable findings
    validate-ticket.py --findings reports/tickets.json --count
                                                          print the number of open tickets (always exit 0)

Tickets are found by the finding fingerprint label (fp-<fingerprint>) that create-ticket.py puts on them.
JIRA_URL / JIRA_USER / JIRA_TOKEN come from Vault (scripts/ci/load-integration-secrets.sh).
"""
import argparse
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from pipeline_kit.jira import JiraClient  # noqa: E402


def open_tickets(client: JiraClient, keys: list[str], findings_file: str | None, project: str) -> list[str]:
    keys = list(keys)
    if findings_file and Path(findings_file).exists():
        for f in json.loads(Path(findings_file).read_text()):
            issue = client.find_by_fingerprint(project, f["fingerprint"])
            # A ticketable finding with no ticket yet counts as open: it has not been triaged.
            keys.append(issue["key"] if issue else f"untracked:{f['fingerprint']}")
    return [k for k in keys if k.startswith("untracked:") or not client.is_closed(k)]


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("keys", nargs="*")
    p.add_argument("--findings")
    p.add_argument("--project", default=os.environ.get("JIRA_PROJECT", "SEC"))
    p.add_argument("--count", action="store_true")
    a = p.parse_args()
    if not os.environ.get("JIRA_URL"):
        # Without Jira every ticketable finding is unresolved, so release still needs approvals.
        n = len(json.loads(Path(a.findings).read_text())) if a.findings and Path(a.findings).exists() else len(a.keys)
        print(n if a.count else f"Jira not configured; {n} finding(s) treated as open")
        return 0 if a.count else (1 if n else 0)
    still_open = open_tickets(JiraClient(), a.keys, a.findings, a.project)
    if a.count:
        print(len(still_open))
        return 0
    print("all tickets closed" if not still_open else f"still open: {', '.join(still_open)}")
    return 1 if still_open else 0


if __name__ == "__main__":
    sys.exit(main())
