#!/usr/bin/env python3
"""Summarise SARIF findings for a GitHub Actions run.

Usage: sarif_summary.py TITLE FILE.sarif [FILE.sarif ...]

Writes a table of findings to the job summary, prints an error annotation for
each one, and exits with status 1 when any finding has level "error" or
"warning". Findings at level "note" are listed but do not fail the run, and
findings that the tool marked as suppressed are skipped.
"""

import json
import os
import sys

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


def location(result):
    for loc in result.get("locations") or []:
        phys = loc.get("physicalLocation", {})
        uri = phys.get("artifactLocation", {}).get("uri", "")
        line = phys.get("region", {}).get("startLine")
        if uri:
            return uri, line
    return "", None


def load_findings(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    findings = []
    for run in data.get("runs") or []:
        driver = run.get("tool", {}).get("driver", {})
        tool = driver.get("name", "unknown tool")
        rules = {r.get("id"): r for r in driver.get("rules") or []}
        for result in run.get("results") or []:
            if result.get("suppressions"):
                continue
            rule_id = result.get("ruleId", "")
            rule = rules.get(rule_id, {})
            level = result.get("level") or rule.get("defaultConfiguration", {}).get("level") or "warning"
            message = result.get("message", {}).get("text", "")
            uri, line = location(result)
            findings.append({
                "tool": tool,
                "rule": rule_id,
                "level": level,
                "message": message.splitlines()[0] if message else "",
                "uri": uri,
                "line": line,
            })
    return findings


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    title, paths = sys.argv[1], sys.argv[2:]

    findings = []
    for path in paths:
        if not os.path.isfile(path):
            print(f"::error::Expected SARIF file {path} was not written, so the scan did not finish.")
            sys.exit(2)
        findings.extend(load_findings(path))

    blocking = [f for f in findings if f["level"] in ("error", "warning")]

    lines = [f"## {title}", ""]
    if not findings:
        lines.append("No findings.")
    else:
        lines.append(f"{len(findings)} finding(s), {len(blocking)} at warning or error level.")
        lines += ["", "| Level | Tool | Rule | Where | What |", "| --- | --- | --- | --- | --- |"]
        for f in findings[:MAX_ROWS]:
            where = f["uri"] + (f":{f['line']}" if f["line"] else "")
            lines.append("| " + " | ".join(cell(x) for x in (f["level"], f["tool"], f["rule"], where, f["message"])) + " |")
        if len(findings) > MAX_ROWS:
            lines.append(f"\n{len(findings) - MAX_ROWS} more are in the Security tab under Code scanning.")
    lines.append("")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    print("\n".join(lines))

    for f in blocking[:MAX_ANNOTATIONS]:
        props = "title=" + escape_property(f"{f['tool']} {f['rule']}")
        if f["uri"] and not f["uri"].startswith(("file:", "/")):
            where = "file=" + escape_property(f["uri"]) + ","
            if f["line"]:
                where += f"line={int(f['line'])},"
            props = where + props
        msg = " ".join(f["message"].split())[:300] or f["rule"]
        print(f"::error {props}::{escape_data(msg)}")

    sys.exit(1 if blocking else 0)


if __name__ == "__main__":
    main()
