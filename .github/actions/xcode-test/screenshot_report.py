"""Builds one self-contained HTML page showing the screen tests' screenshots, so they can be looked at
in the browser straight from the run, without downloading and unzipping anything.

Usage: screenshot_report.py <exported folder> <xcresult> <output .html> <title>
<exported folder> is the output of `xcresulttool export attachments` (files named by UUID plus
manifest.json). Each picture is shrunk with `sips` and embedded in the page as base64, so the page
has no links to other files. Each test is shown with its result (passed, failed, known issue).
"""
import base64
import datetime
import html
import json
import os
import re
import subprocess
import sys
import tempfile

source, xcresult, output, title = sys.argv[1:5]
IMAGE_TYPES = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg"}


def entries(node, test_id=""):
    """Yields (test identifier, attachment dict) for every attachment in the manifest, whatever its nesting."""
    if isinstance(node, dict):
        test_id = node.get("testIdentifier", test_id)
        if "exportedFileName" in node:
            yield test_id, node
        for value in node.values():
            yield from entries(value, test_id)
    elif isinstance(node, list):
        for value in node:
            yield from entries(value, test_id)


def test_results():
    """Maps "Class/testName()" to its result, read from the result bundle. Empty if it can't be read."""
    try:
        raw = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "tests", "--path", xcresult],
                             capture_output=True, text=True, check=True, timeout=120).stdout
        data = json.loads(raw)
    except Exception as error:  # the page still works without results
        print(f"Couldn't read test results: {error}", file=sys.stderr)
        return {}
    results = {}

    def walk(node, parent=""):
        if isinstance(node, dict):
            name = node.get("name", "")
            if node.get("nodeType") == "Test Case":
                results[f"{parent}/{name}"] = node.get("result", "")
            for child in node.get("children", []):
                walk(child, name if node.get("nodeType") == "Test Suite" else parent)
        elif isinstance(node, list):
            for child in node:
                walk(child, parent)

    walk(data.get("testNodes", []))
    return results


def picture(path):
    """Returns (mime type, base64) for the picture, shrunk to 900 px on its long side as a JPEG when sips can."""
    with tempfile.TemporaryDirectory() as tmp:
        small = os.path.join(tmp, "small.jpg")
        try:
            subprocess.run(["sips", "-Z", "900", "-s", "format", "jpeg", "-s", "formatOptions", "75", path,
                            "--out", small], capture_output=True, check=True, timeout=60)
            with open(small, "rb") as f:
                return "image/jpeg", base64.b64encode(f.read()).decode()
        except Exception:
            with open(path, "rb") as f:
                return IMAGE_TYPES[os.path.splitext(path)[1].lower()], base64.b64encode(f.read()).decode()


def label_of(attachment):
    label = attachment.get("suggestedHumanReadableName") or attachment["exportedFileName"]
    # Xcode appends "_<index>_<UUID>" to the attachment's own name; drop it.
    return re.sub(r"_\d+_[0-9A-Fa-f-]{36}(\.\w+)?$", "", os.path.splitext(label)[0])


def sort_key(label):
    """Sorts "2 New alarm" before "10 Done", and names without a number after numbered ones."""
    match = re.match(r"(\d+)", label)
    return (int(match.group(1)) if match else 10**6, label)


manifest_path = os.path.join(source, "manifest.json")
tests = {}
if os.path.exists(manifest_path):
    with open(manifest_path) as f:
        for test_id, attachment in entries(json.load(f)):
            path = os.path.join(source, attachment["exportedFileName"])
            if os.path.splitext(path)[1].lower() in IMAGE_TYPES and os.path.exists(path):
                tests.setdefault(test_id, []).append((label_of(attachment), path,
                                                      bool(attachment.get("isAssociatedWithFailure"))))

results = test_results()
STYLE = {"Passed": ("passed", "#1a7f37"), "Failed": ("failed", "#cf222e"),
         "Expected Failure": ("passed with a known issue", "#9a6700"), "Skipped": ("skipped", "#6e7781")}

env = os.environ
run_url = f"{env.get('GITHUB_SERVER_URL', 'https://github.com')}/{env.get('GITHUB_REPOSITORY', '')}/actions/runs/{env.get('GITHUB_RUN_ID', '')}"
branch = env.get("GITHUB_HEAD_REF") or env.get("GITHUB_REF_NAME", "")
commit = env.get("GITHUB_SHA", "")[:7]
when = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")

parts = [f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<style>
  :root {{ color-scheme: light dark; }}
  body {{ font: 15px/1.45 -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; margin: 24px; }}
  h1 {{ font-size: 22px; margin: 0 0 4px; }}
  .meta {{ color: GrayText; margin-bottom: 24px; }}
  section {{ margin: 0 0 32px; }}
  h2 {{ font-size: 17px; margin: 0 0 10px; }}
  .result {{ font-size: 13px; font-weight: 600; margin-left: 8px; }}
  .shots {{ display: flex; flex-wrap: wrap; gap: 16px; }}
  figure {{ margin: 0; width: 260px; }}
  figure img {{ width: 100%; border: 1px solid #8884; border-radius: 10px; cursor: zoom-in; display: block; }}
  figure input {{ display: none; }}
  figure:has(input:checked) {{ width: 100%; max-width: 640px; }}
  figure:has(input:checked) img {{ cursor: zoom-out; }}
  figcaption {{ font-size: 13px; margin-top: 6px; }}
  .fail {{ color: #cf222e; }}
  a {{ color: inherit; }}
</style></head><body>
<h1>{html.escape(title)}</h1>
<div class="meta">Branch {html.escape(branch)} at {html.escape(commit)}, {when}.
<a href="{html.escape(run_url)}">Open the run</a>. Click a picture to make it bigger, and again to shrink it.</div>
"""]

if not tests:
    parts.append("<p>The tests attached no screenshots.</p>")
for test_id in sorted(tests):
    cls, _, name = test_id.partition("/")
    result = results.get(test_id, "")
    word, colour = STYLE.get(result, (result.lower(), "GrayText"))
    badge = f'<span class="result" style="color:{colour}">{html.escape(word)}</span>' if word else ""
    pretty = re.sub(r"^test", "", name.replace("()", ""))
    pretty = re.sub(r"(?<=[a-z])(?=[A-Z])", " ", pretty).capitalize()
    parts.append(f'<section><h2>{html.escape(pretty)}{badge}</h2>'
                 f'<div class="meta">{html.escape(cls)}.{html.escape(name)}</div><div class="shots">')
    for label, path, failed in sorted(tests[test_id], key=lambda item: sort_key(item[0])):
        mime, data = picture(path)
        note = ' <span class="fail">(taken at a failure)</span>' if failed else ""
        shot_id = f"shot{len(parts)}"
        parts.append(f'<figure><input type="checkbox" id="{shot_id}"><label for="{shot_id}">'
                     f'<img alt="{html.escape(label)}" src="data:{mime};base64,{data}"></label>'
                     f'<figcaption>{html.escape(label)}{note}</figcaption></figure>')
    parts.append("</div></section>")
parts.append("</body></html>\n")

with open(output, "w") as f:
    f.write("".join(parts))
count = sum(len(shots) for shots in tests.values())
print(f"Wrote {output}: {count} screenshots from {len(tests)} tests, {os.path.getsize(output) // 1024} KB")
