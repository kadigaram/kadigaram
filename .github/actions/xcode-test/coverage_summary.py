"""Turns `xccov view --report --only-targets --json` output into a Markdown table for the job summary.

Usage: coverage_summary.py <coverage.json> <run name>
Test bundles and third-party packages (Solar) are left out, so the table shows Kadigaram's own code.
"""
import json
import sys

path, run_name = sys.argv[1], sys.argv[2]
with open(path) as f:
    data = json.load(f)
targets = data if isinstance(data, list) else data.get("targets", [])

rows = []
for t in targets:
    name = t.get("name", "")
    if name.endswith(".xctest") or name.startswith("Solar") or "Tests" in name:
        continue
    executable = t.get("executableLines", 0)
    if not executable:
        continue
    covered = t.get("coveredLines", 0)
    rows.append((name, covered, executable))

print(f"### Code coverage: {run_name}\n")
if not rows:
    print("No coverage data for Kadigaram's own code in this run.\n")
    sys.exit(0)
print("| Target | Lines covered | Coverage |")
print("| --- | ---: | ---: |")
for name, covered, executable in sorted(rows):
    print(f"| {name} | {covered} of {executable} | {100.0 * covered / executable:.1f}% |")
print()
