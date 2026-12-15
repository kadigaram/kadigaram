"""Gives the files from `xcresulttool export attachments` readable names.

Usage: name_attachments.py <exported folder> <output folder>
The export names each file by a UUID and lists the real names in manifest.json. This copies every
attachment to "<TestClass>.<testName> - <attachment name>.<ext>" and prints a Markdown list for the
job summary, so the screenshots can be found by screen in the downloaded artifact.
"""
import json
import os
import re
import shutil
import sys

source, target = sys.argv[1], sys.argv[2]
manifest_path = os.path.join(source, "manifest.json")
if not os.path.exists(manifest_path):
    print("### Screenshots\n\nThe tests attached no screenshots.\n")
    sys.exit(0)

with open(manifest_path) as f:
    manifest = json.load(f)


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


def clean(text):
    text = re.sub(r"[^\w\-. ()]+", "_", text).strip(" ._")
    return text or "attachment"


written = []
used = set()
for test_id, attachment in entries(manifest):
    exported = attachment["exportedFileName"]
    src = os.path.join(source, exported)
    if not os.path.exists(src):
        continue
    ext = os.path.splitext(exported)[1]
    label = attachment.get("suggestedHumanReadableName") or exported
    # Xcode appends "_<index>_<UUID>" to the attachment's own name; drop it.
    label = re.sub(r"_\d+_[0-9A-Fa-f-]{36}(\.\w+)?$", "", os.path.splitext(label)[0])
    test = clean(test_id.replace("/", ".").replace("()", ""))
    base = f"{test} - {clean(label)}"
    name = base + ext
    n = 2
    while name in used:
        name = f"{base} ({n}){ext}"
        n += 1
    used.add(name)
    shutil.copy(src, os.path.join(target, name))
    failed = " (attached to a failure)" if attachment.get("isAssociatedWithFailure") else ""
    written.append(name + failed)

print("### Screenshots\n")
if written:
    print(f"{len(written)} files are in the screenshots artifact at the bottom of this run's Summary page:\n")
    for name in sorted(written):
        print(f"- {name}")
else:
    print("The tests attached no screenshots.")
print()
