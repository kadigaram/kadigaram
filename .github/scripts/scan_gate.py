#!/usr/bin/env python3
"""Pass or fail a security scan job from its open code scanning alerts.

Usage: scan_gate.py TITLE CATEGORY SARIF_FILE

Run this after the SARIF file has been uploaded (the upload waits until GitHub
has processed it). The script lists the open alerts that the upload with this
CATEGORY left on the current branch, writes them to the job summary with a
link to each, and exits with status 1 if there are any.

It reads alerts rather than the SARIF file, so an alert that is dismissed in the
Security tab (as a false positive, or "won't fix") stops failing the run.
"""

import json
import os
import sys
import urllib.parse
import urllib.request

MAX_ROWS = 50
MAX_ANNOTATIONS = 20


def cell(text):
    """Make text safe for one Markdown table cell."""
    text = " ".join(str(text).split())
    return text.replace("|", "\\|")[:200]


def escape_data(text):
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def escape_property(text):
    return escape_data(text).replace(":", "%3A").replace(",", "%2C")


def open_alerts(ref, category):
    api = os.environ.get("GITHUB_API_URL", "https://api.github.com")
    repo = os.environ["GITHUB_REPOSITORY"]
    token = os.environ["GITHUB_TOKEN"]
    alerts, page = [], 1
    while True:
        query = urllib.parse.urlencode({"ref": ref, "state": "open", "per_page": 100, "page": page})
        req = urllib.request.Request(
            f"{api}/repos/{repo}/code-scanning/alerts?{query}",
            headers={
                "Authorization": f"Bearer {token}",
                "Accept": "application/vnd.github+json",
                "X-GitHub-Api-Version": "2022-11-28",
            },
        )
        with urllib.request.urlopen(req, timeout=60) as resp:
            batch = json.load(resp)
        alerts += [a for a in batch if (a.get("most_recent_instance") or {}).get("category") == category]
        if len(batch) < 100:
            return alerts
        page += 1


def describe(alert):
    rule = alert.get("rule") or {}
    inst = alert.get("most_recent_instance") or {}
    loc = inst.get("location") or {}
    return {
        "number": alert.get("number"),
        "url": alert.get("html_url", ""),
        "tool": (alert.get("tool") or {}).get("name", ""),
        "rule": rule.get("id", ""),
        "severity": rule.get("security_severity_level") or rule.get("severity") or "",
        "path": loc.get("path", ""),
        "line": loc.get("start_line"),
        "message": ((inst.get("message") or {}).get("text") or rule.get("description") or "").strip(),
    }


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    title, category, sarif = sys.argv[1:]

    if not os.path.isfile(sarif):
        print(f"::error::The scan did not write {sarif}, so it did not finish.")
        sys.exit(2)

    alerts = [describe(a) for a in open_alerts(os.environ["GITHUB_REF"], category)]

    lines = [f"## {title}", ""]
    if not alerts:
        lines.append("No open findings.")
    else:
        lines.append(
            f"{len(alerts)} open finding(s). Fix each one, or dismiss it in the Security tab "
            "if it is a false positive, and the next run passes."
        )
        lines += ["", "| Alert | Severity | Rule | Where | What |", "| --- | --- | --- | --- | --- |"]
        for a in alerts[:MAX_ROWS]:
            where = a["path"] + (f":{a['line']}" if a["line"] else "")
            link = f"[#{a['number']}]({a['url']})"
            lines.append("| " + " | ".join([link] + [cell(x) for x in (a["severity"], a["rule"], where, a["message"])]) + " |")
        if len(alerts) > MAX_ROWS:
            lines.append(f"\n{len(alerts) - MAX_ROWS} more are in the Security tab under Code scanning.")
    lines.append("")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    print("\n".join(lines))

    for a in alerts[:MAX_ANNOTATIONS]:
        props = "title=" + escape_property(f"{a['tool']} {a['rule']}")
        if a["path"]:
            where = "file=" + escape_property(a["path"]) + ","
            if a["line"]:
                where += f"line={int(a['line'])},"
            props = where + props
        msg = " ".join((a["message"] or a["rule"]).split())[:300]
        print(f"::error {props}::{escape_data(msg)}")

    sys.exit(1 if alerts else 0)


if __name__ == "__main__":
    main()
