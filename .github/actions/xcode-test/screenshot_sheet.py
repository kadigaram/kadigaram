"""Puts every screenshot from the screen tests onto one picture, grouped by test with each test's result,
so they can be looked at straight from the run in the browser, without downloading or unzipping.

Usage: screenshot_sheet.py <exported folder> <xcresult> <output .png>
<exported folder> is the output of `xcresulttool export attachments` (files named by UUID plus
manifest.json). Needs Pillow.
"""
import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

source, xcresult, output = sys.argv[1:4]
IMAGE_TYPES = {".png", ".jpg", ".jpeg"}
SHOT_WIDTH, PER_ROW, GAP, MARGIN = 300, 5, 24, 32
RESULTS = {"Passed": ("passed", (26, 127, 55)), "Failed": ("failed", (207, 34, 46)),
           "Expected Failure": ("passed with a known issue", (154, 103, 0)), "Skipped": ("skipped", (110, 119, 129))}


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
    except Exception as error:  # the sheet still works without results
        print(f"Couldn't read test results: {error}", file=sys.stderr)
        return {}
    results = {}

    def walk(node, suite=""):
        if isinstance(node, dict):
            if node.get("nodeType") == "Test Case":
                results[f"{suite}/{node.get('name', '')}"] = node.get("result", "")
            next_suite = node.get("name", "") if node.get("nodeType") == "Test Suite" else suite
            for child in node.get("children", []):
                walk(child, next_suite)
        elif isinstance(node, list):
            for child in node:
                walk(child, suite)

    walk(data.get("testNodes", []))
    return results


def label_of(attachment):
    label = attachment.get("suggestedHumanReadableName") or attachment["exportedFileName"]
    # Xcode appends "_<index>_<UUID>" to the attachment's own name; drop it.
    return re.sub(r"_\d+_[0-9A-Fa-f-]{36}(\.\w+)?$", "", os.path.splitext(label)[0])


def sort_key(item):
    match = re.match(r"(\d+)", item[0])
    return (int(match.group(1)) if match else 10**6, item[0])


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:  # Pillow before 10.1
        return ImageFont.load_default()


def wrap(draw, text, face, width):
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=face) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    return lines + ([line] if line else [])


tests = {}
manifest_path = os.path.join(source, "manifest.json")
if os.path.exists(manifest_path):
    with open(manifest_path) as f:
        for test_id, attachment in entries(json.load(f)):
            path = os.path.join(source, attachment["exportedFileName"])
            if os.path.splitext(path)[1].lower() in IMAGE_TYPES and os.path.exists(path):
                tests.setdefault(test_id, []).append(
                    (label_of(attachment), path, bool(attachment.get("isAssociatedWithFailure"))))
if not tests:
    print("The tests attached no screenshots, so there is no sheet.")
    sys.exit(0)

results = test_results()
title_font, test_font, caption_font = font(34), font(26), font(18)
measure = ImageDraw.Draw(Image.new("RGB", (1, 1)))
width = MARGIN * 2 + PER_ROW * SHOT_WIDTH + (PER_ROW - 1) * GAP

# Lay everything out first, then draw.
blocks, y = [], MARGIN + 72
for test_id in sorted(tests):
    cls, _, name = test_id.partition("/")
    pretty = re.sub(r"(?<=[a-z])(?=[A-Z])", " ", re.sub(r"^test", "", name.replace("()", ""))).capitalize()
    word, colour = RESULTS.get(results.get(test_id, ""), ("", (110, 119, 129)))
    shots = []
    for label, path, failed in sorted(tests[test_id], key=sort_key):
        picture = Image.open(path).convert("RGB")
        picture = picture.resize((SHOT_WIDTH, round(picture.height * SHOT_WIDTH / picture.width)))
        caption = wrap(measure, label + (" (taken at a failure)" if failed else ""), caption_font, SHOT_WIDTH)
        shots.append((picture, caption, failed))
    rows = [shots[i:i + PER_ROW] for i in range(0, len(shots), PER_ROW)]
    heights = [max(p.height for p, _, _ in row) + 12 + 24 * max(len(c) for _, c, _ in row) for row in rows]
    blocks.append((pretty, f"{cls}.{name}", word, colour, rows, heights, y))
    y += 70 + sum(heights) + GAP * len(rows) + 20
sheet = Image.new("RGB", (width, y + MARGIN), "white")
draw = ImageDraw.Draw(sheet)
draw.text((MARGIN, MARGIN), "Kadigaram screen tests", fill=(31, 35, 40), font=title_font)
for pretty, full_name, word, colour, rows, heights, top in blocks:
    draw.text((MARGIN, top), pretty, fill=(31, 35, 40), font=test_font)
    if word:
        draw.text((MARGIN + measure.textlength(pretty, font=test_font) + 16, top + 4), word, fill=colour, font=caption_font)
    draw.text((MARGIN, top + 34), full_name, fill=(110, 119, 129), font=caption_font)
    row_top = top + 70
    for row, height in zip(rows, heights):
        for index, (picture, caption, failed) in enumerate(row):
            x = MARGIN + index * (SHOT_WIDTH + GAP)
            sheet.paste(picture, (x, row_top))
            draw.rectangle((x, row_top, x + picture.width - 1, row_top + picture.height - 1), outline=(208, 215, 222))
            for n, line in enumerate(caption):
                draw.text((x, row_top + picture.height + 8 + 24 * n), line,
                          fill=(207, 34, 46) if failed else (31, 35, 40), font=caption_font)
        row_top += height + GAP

sheet.save(output, optimize=True)
count = sum(len(shots) for shots in tests.values())
print(f"Wrote {output}: {count} screenshots from {len(tests)} tests, {width}x{sheet.height}, "
      f"{os.path.getsize(output) // 1024} KB")
