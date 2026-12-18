"""Command line used by both CI platforms:  python -m pipeline_kit <command> ...

Exit codes: 0 = proceed, 1 = blocked, 2 = waiting for an approval (pipelines map 2 to a manual gate).
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

from pipeline_kit import findings as fnd
from pipeline_kit import gate as gt
from pipeline_kit import governance, promotion, teams
from pipeline_kit.gate import GateResult

EXIT = {"merge": 0, "deploy": 0, "release": 0, "await_approval": 2, "block": 1, "return_to_source": 1}


def _summary_md(res: dict) -> str:
    c = res["counts"]
    lines = [f"### Security gate: `{res['branch']}` — {'BLOCKED' if res['blocked'] else 'passed'}",
             f"critical {c['critical']} · high {c['high']} · medium {c['medium']} · low {c['low']}", ""]
    for f in res["blocking"][:25]:
        lines.append(f"- **{f['severity']}** {f['rule_id']} ({f['tool']}) {f['component']} `{f['location']}`")
    if len(res["blocking"]) > 25:
        lines.append(f"- … and {len(res['blocking']) - 25} more (see gate.json)")
    for e in res["excepted"]:
        lines.append(f"- excepted: {e['finding']} under {e['exception']}")
    if res.get("unfixed_tracked"):
        lines.append(f"- {res['unfixed_tracked']} vulnerabilities without an upstream fix are tracked, not blocking")
    return "\n".join(lines) + "\n"


def _write_summary(md: str) -> None:
    target = os.environ.get("GITHUB_STEP_SUMMARY")
    if target:
        with open(target, "a", encoding="utf-8") as fh:
            fh.write(md)


def _gate_from(path: str) -> GateResult:
    d = json.loads(Path(path).read_text())
    blocking = [fnd.Finding(**{k: v for k, v in f.items() if k != "fingerprint"}) for f in d["blocking"]]
    r = GateResult(branch=d["branch"], blocked=d["blocked"], blocking=blocking,
                   new_critical=[f for f in blocking if f.severity == "critical"], counts=d["counts"], reasons=d["reasons"])
    r.to_ticket = [f for f in blocking]
    return r


def cmd_gate(a) -> int:
    findings = fnd.load_many(a.results)
    baseline = None
    if a.baseline and Path(a.baseline).exists():
        baseline = set(json.loads(Path(a.baseline).read_text()))
    res = gt.evaluate(findings, a.branch, baseline=baseline, project=a.project)
    summary = res.summary()
    if a.out:
        Path(a.out).write_text(json.dumps(summary, indent=2))
    if a.ticket_out:
        Path(a.ticket_out).write_text(json.dumps([f.as_dict() for f in res.to_ticket], indent=2))
    md = _summary_md(summary)
    print(md)
    _write_summary(md)
    return 1 if res.blocked else 0


def cmd_baseline(a) -> int:
    fps = sorted({f.fingerprint for f in fnd.load_many(a.results)})
    Path(a.out).write_text(json.dumps(fps))
    print(f"{len(fps)} fingerprints -> {a.out}")
    return 0


def _flag(v: str | None) -> bool | None:
    return None if v in (None, "", "pending") else v.lower() in ("1", "true", "yes", "approved")


def cmd_promote(a) -> int:
    g = _gate_from(a.gate) if a.gate else GateResult(branch=a.stage, blocked=False, counts={})
    if a.stage == "predev-to-dev":
        out = promotion.predev_to_dev(g, _flag(a.dev_lead_approved))
    elif a.stage == "dev-to-qa":
        out = promotion.dev_to_qa(_flag(a.pipeline_ok) is not False, g)
    elif a.stage == "qa":
        out = promotion.qa_pipeline(_flag(a.tests_passed) is not False, g, _flag(a.mr_created) is not False,
                                    a.open_critical_tickets, _flag(a.approved))
    elif a.stage == "release":
        out = promotion.release(g, _flag(a.approved), _flag(a.deploy_ok))
    elif a.stage == "hotfix":
        out = promotion.hotfix(g, _flag(a.approved))
    else:
        out = promotion.branch_scan(g, a.stage)
    print(json.dumps(out.as_dict(), indent=2))
    _write_summary(f"### Promotion `{a.stage}`: {out.action}\n{out.edge}\n")
    if a.out:
        Path(a.out).write_text(json.dumps(out.as_dict(), indent=2))
    return EXIT[out.action]


def cmd_check_branch(a) -> int:
    err = governance.check_branch(a.name)
    print(err or f"branch '{a.name}' ok")
    return 1 if err else 0


def cmd_check_commits(a) -> int:
    if a.range:
        log = subprocess.run(["git", "log", "--format=%H%x00%B%x1e", a.range], capture_output=True, text=True, check=True).stdout
        msgs = [m.split("\0", 1) for m in log.split("\x1e") if m.strip()]
    else:
        msgs = [("message", Path(a.file).read_text())]
    bad = [(sha[:10], err) for sha, body in msgs if (err := governance.check_commit(body))]
    for sha, err in bad:
        print(f"{sha.strip()}: {err}")
    print(f"{len(msgs) - len(bad)}/{len(msgs)} commit messages follow the policy")
    return 1 if bad else 0


def cmd_validate_exceptions(a) -> int:
    problems = gt.validate_exceptions()
    for p in problems:
        print(p)
    print("exceptions file valid" if not problems else f"{len(problems)} problem(s)")
    return 1 if problems else 0


def classify(base: str, head: str) -> tuple[str, str]:
    """Map a merge/pull request (or a push when base is empty) to (gate policy branch, promotion stage).

    The diagram gates the *transition*: an MR into dev is judged by the Dev Security Scan Policy using the
    predev policy (new criticals need a dev-lead), an MR into main by the Master Security Scan Policy, and so on.
    """
    h = gt.branch_class(head)
    if not base:  # push pipeline: scan the branch itself
        return h, {"main": "main", "hotfix": "hotfix"}.get(h, h if h in ("predev", "dev", "qa") else "predev")
    b = gt.branch_class(base)
    if h == "hotfix":
        return "hotfix", "hotfix"
    if b == "main":
        return "main", "release"
    if b == "qa":
        return "qa", "dev-to-qa"
    if b == "dev":
        return "predev", "predev-to-dev"
    return "feature", "predev"


def cmd_classify(a) -> int:
    policy, stage = classify(a.base or "", a.head)
    print(f"branch-class={policy}")
    print(f"stage={stage}")
    return 0


def cmd_approvals(a) -> int:
    """Check recorded approvals (e.g. exported from the MR/PR API) against the approval matrix."""
    items = json.loads(Path(a.file).read_text())
    approvals = [governance.Approval(user=i["user"], roles=i["roles"], sha=i["sha"]) for i in items]
    missing = governance.check_approvals(a.gate, approvals, head_sha=a.head_sha, author=a.author)
    print("approvals satisfied" if not missing else f"missing: {', '.join(missing)}")
    return 0 if not missing else 2


def cmd_notify(a) -> int:
    values = dict(kv.split("=", 1) for kv in a.values)
    teams.send(a.template, dry_run=a.dry_run, **values)
    return 0


def cmd_tickets(a) -> int:
    from pipeline_kit.jira import JiraClient, sync

    items = json.loads(Path(a.findings).read_text())
    fs = [fnd.Finding(**{k: v for k, v in f.items() if k != "fingerprint"}) for f in items]
    if not fs:
        print("no findings need tickets")
        return 0
    if a.dry_run or not os.environ.get("JIRA_URL"):
        for f in fs:
            print(f"would sync ticket for {f.severity} {f.rule_id} ({f.fingerprint})")
        return 0
    ctx = {"repository": os.environ.get("CI_PROJECT_PATH") or os.environ.get("GITHUB_REPOSITORY", ""),
           "sha": os.environ.get("CI_COMMIT_SHA") or os.environ.get("GITHUB_SHA", ""), "branch": a.branch,
           "pipeline_url": os.environ.get("CI_PIPELINE_URL") or os.environ.get("PIPELINE_URL", ""), "owner": a.owner}
    res = sync(JiraClient(), a.project, fs, ctx, gt.load_policy()["sla_days"])
    print(json.dumps(res, indent=2))
    return 0


def main(argv: list[str] | None = None) -> None:
    p = argparse.ArgumentParser(prog="pipeline_kit")
    sub = p.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("gate", help="evaluate scanner results against the branch policy")
    g.add_argument("--branch", required=True)
    g.add_argument("--results", nargs="+", required=True)
    g.add_argument("--baseline")
    g.add_argument("--project", default="")
    g.add_argument("--out")
    g.add_argument("--ticket-out")
    g.set_defaults(fn=cmd_gate)
    b = sub.add_parser("baseline", help="record finding fingerprints of a branch")
    b.add_argument("--results", nargs="+", required=True)
    b.add_argument("--out", required=True)
    b.set_defaults(fn=cmd_baseline)
    pr = sub.add_parser("promote", help="apply the pipeline diagram's promotion rules")
    pr.add_argument("--stage", required=True,
                    choices=["predev-to-dev", "dev-to-qa", "qa", "release", "hotfix", "predev", "dev", "main"])
    pr.add_argument("--gate")
    pr.add_argument("--dev-lead-approved")
    pr.add_argument("--pipeline-ok")
    pr.add_argument("--tests-passed")
    pr.add_argument("--mr-created")
    pr.add_argument("--open-critical-tickets", type=int, default=0)
    pr.add_argument("--approved")
    pr.add_argument("--deploy-ok")
    pr.add_argument("--out")
    pr.set_defaults(fn=cmd_promote)
    cb = sub.add_parser("check-branch")
    cb.add_argument("name")
    cb.set_defaults(fn=cmd_check_branch)
    cc = sub.add_parser("check-commits")
    cc.add_argument("--range")
    cc.add_argument("--file")
    cc.set_defaults(fn=cmd_check_commits)
    ve = sub.add_parser("validate-exceptions")
    ve.set_defaults(fn=cmd_validate_exceptions)
    cl = sub.add_parser("classify", help="map an MR/PR (base, head) or a push (head) to gate policy and stage")
    cl.add_argument("--base", default="")
    cl.add_argument("--head", required=True)
    cl.set_defaults(fn=cmd_classify)

    ap = sub.add_parser("approvals", help="check approvals against governance/policies/approval-matrix.yaml")
    ap.add_argument("--gate", required=True)
    ap.add_argument("--file", required=True, help='JSON list of {"user", "roles", "sha"}')
    ap.add_argument("--head-sha", required=True)
    ap.add_argument("--author", required=True)
    ap.set_defaults(fn=cmd_approvals)

    n = sub.add_parser("notify", help="send a Teams card")
    n.add_argument("template")
    n.add_argument("values", nargs="*", help="key=value pairs for the card")
    n.add_argument("--dry-run", action="store_true")
    n.set_defaults(fn=cmd_notify)
    t = sub.add_parser("tickets", help="create/update Jira tickets for findings (deduplicated)")
    t.add_argument("--findings", required=True)
    t.add_argument("--project", default=os.environ.get("JIRA_PROJECT", "SEC"))
    t.add_argument("--branch", default="")
    t.add_argument("--owner", default="")
    t.add_argument("--dry-run", action="store_true")
    t.set_defaults(fn=cmd_tickets)
    a = p.parse_args(argv)
    sys.exit(a.fn(a))
