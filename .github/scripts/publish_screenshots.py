"""Turns the screen tests' screenshots into a picture sheet and, on a pull request, a comment body.

Usage:
  publish_screenshots.py <screenshots folder> --sheet <out.png>
      [--images <folder> --image-url <base URL> --comment <out.md> --sha <commit> --run-url <URL>]

<screenshots folder> is the screens-screenshots artifact: files named "<Class>.<test> - <name>.png"
(see .github/actions/xcode-test/name_attachments.py) and test-results.json from xcresulttool.
--sheet draws every screenshot on one PNG, grouped by test with its result.
--images writes a small JPEG of each screenshot to <folder>, and --comment writes a Markdown comment that
shows them from <base URL>/<file>. Needs Pillow.
"""
import argparse
import html
import json
import os
import re

from PIL import Image, ImageDraw, ImageFont

MARKER = "<!-- kadigaram-screenshots -->"
RESULTS = {"Passed": ("passed", (26, 127, 55), "✅"), "Failed": ("failed", (207, 34, 46), "❌"),
           "Expected Failure": ("passed with a known issue", (154, 103, 0), "⚠️"),
           "Skipped": ("skipped", (110, 119, 129), "⏭️")}
SHOT_WIDTH, PER_ROW, GAP, MARGIN = 300, 5, 24, 32

parser = argparse.ArgumentParser()
parser.add_argument("folder")
parser.add_argument("--sheet")
parser.add_argument("--images")
parser.add_argument("--image-url")
parser.add_argument("--comment")
parser.add_argument("--sha", default="")
parser.add_argument("--run-url", default="")
args = parser.parse_args()


def load_results():
    """Maps "Class.testName" to its result, or {} when test-results.json is missing."""
    path = os.path.join(args.folder, "test-results.json")
    if not os.path.exists(path):
        return {}
    with open(path) as f:
        data = json.load(f)
    results = {}

    def walk(node, suite=""):
        if isinstance(node, dict):
            if node.get("nodeType") == "Test Case":
                results[f"{suite}.{node.get('name', '').replace('()', '')}"] = node.get("result", "")
            next_suite = node.get("name", "") if node.get("nodeType") == "Test Suite" else suite
            for child in node.get("children", []):
                walk(child, next_suite)
        elif isinstance(node, list):
            for child in node:
                walk(child, suite)

    walk(data.get("testNodes", []))
    return results


def order(label):
    match = re.match(r"(\d+)", label)
    return (int(match.group(1)) if match else 10**6, label)


def pretty(test):
    name = test.split(".")[-1]
    return re.sub(r"(?<=[a-z])(?=[A-Z])", " ", re.sub(r"^test", "", name)).capitalize()


tests = {}
for file in sorted(os.listdir(args.folder)):
    stem, ext = os.path.splitext(file)
    if ext.lower() not in (".png", ".jpg", ".jpeg") or " - " not in stem:
        continue
    test, label = stem.split(" - ", 1)
    tests.setdefault(test, []).append((label, os.path.join(args.folder, file)))
for shots in tests.values():
    shots.sort(key=lambda shot: order(shot[0]))
results = load_results()
count = sum(len(shots) for shots in tests.values())
print(f"Found {count} screenshots from {len(tests)} tests")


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


def make_sheet(output):
    title_font, test_font, caption_font = font(34), font(26), font(18)
    measure = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    width = MARGIN * 2 + PER_ROW * SHOT_WIDTH + (PER_ROW - 1) * GAP
    blocks, y = [], MARGIN + 72
    for test in sorted(tests):
        word, colour, _ = RESULTS.get(results.get(test, ""), ("", (110, 119, 129), ""))
        shots = []
        for label, path in tests[test]:
            picture = Image.open(path).convert("RGB")
            picture = picture.resize((SHOT_WIDTH, round(picture.height * SHOT_WIDTH / picture.width)))
            shots.append((picture, wrap(measure, label, caption_font, SHOT_WIDTH)))
        rows = [shots[i:i + PER_ROW] for i in range(0, len(shots), PER_ROW)]
        heights = [max(p.height for p, _ in row) + 12 + 24 * max(len(c) for _, c in row) for row in rows]
        blocks.append((pretty(test), test, word, colour, rows, heights, y))
        y += 70 + sum(heights) + GAP * len(rows) + 20
    sheet = Image.new("RGB", (width, y + MARGIN), "white")
    draw = ImageDraw.Draw(sheet)
    draw.text((MARGIN, MARGIN), "Kadigaram screen tests", fill=(31, 35, 40), font=title_font)
    for name, full_name, word, colour, rows, heights, top in blocks:
        draw.text((MARGIN, top), name, fill=(31, 35, 40), font=test_font)
        if word:
            draw.text((MARGIN + measure.textlength(name, font=test_font) + 16, top + 4), word, fill=colour,
                      font=caption_font)
        draw.text((MARGIN, top + 34), full_name, fill=(110, 119, 129), font=caption_font)
        row_top = top + 70
        for row, height in zip(rows, heights):
            for index, (picture, caption) in enumerate(row):
                x = MARGIN + index * (SHOT_WIDTH + GAP)
                sheet.paste(picture, (x, row_top))
                draw.rectangle((x, row_top, x + picture.width - 1, row_top + picture.height - 1),
                               outline=(208, 215, 222))
                for n, line in enumerate(caption):
                    draw.text((x, row_top + picture.height + 8 + 24 * n), line, fill=(31, 35, 40), font=caption_font)
            row_top += height + GAP
    sheet.save(output, optimize=True)
    print(f"Wrote {output}, {sheet.width}x{sheet.height}, {os.path.getsize(output) // 1024} KB")


def slug(text):
    return re.sub(r"[^A-Za-z0-9]+", "-", text).strip("-").lower()


def make_comment(images, base_url, output):
    os.makedirs(images, exist_ok=True)
    short = args.sha[:7]
    lines = [MARKER, f"### 📱 Screen test screenshots", "",
             f"From commit `{short}`" + (f" ([run]({args.run_url}))" if args.run_url else "")
             + ". This comment is updated after each run.", ""]
    if not tests:
        lines.append("The screen tests attached no screenshots this time.")
    for test in sorted(tests):
        word, _, icon = RESULTS.get(results.get(test, ""), ("", None, ""))
        lines += [f"#### {icon} {pretty(test)}" + (f": {word}" if word else ""), "", "<table><tr>"]
        for n, (label, path) in enumerate(tests[test]):
            name = f"{slug(test)}-{slug(label)}.jpg"
            picture = Image.open(path).convert("RGB")
            picture.thumbnail((400, 2000))
            picture.save(os.path.join(images, name), quality=80, optimize=True)
            if n and n % 4 == 0:
                lines.append("</tr><tr>")
            lines.append(f'<td align="center" valign="top"><img src="{base_url}/{name}" width="180" '
                         f'alt="{html.escape(label)}"><br><sub>{html.escape(label)}</sub></td>')
        lines += ["</tr></table>", ""]
    with open(output, "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"Wrote {output} and {count} pictures in {images}")


if args.sheet and tests:
    make_sheet(args.sheet)
if args.comment:
    make_comment(args.images, args.image_url.rstrip("/"), args.comment)
