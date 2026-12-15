#!/usr/bin/env python3
"""Check that every text the app shows has a translation in English, Tamil and Sanskrit.

It checks three things:
1. Every key in the English Localizable.strings is also in the Tamil and Sanskrit files, with a value
   that isn't empty, and no file lists the same key twice.
2. Every localization key written in the Swift code (a string literal such as "month_thai" or "tithi_ekadhasi"
   that starts like a key the English file already uses) is in the English file.
3. It warns, without failing, about keys that only Tamil or Sanskrit has, and about keys that no Swift code
   names (they may be built at run time; TranslationCoverageTests checks those in the app itself).
   A missing translation of a key the code never names is also only a warning.

Known gaps can be listed in KNOWN_MISSING (language, key) or KNOWN_UNDEFINED (key used in code but not in
English). They are printed as warnings, and the check fails once one of them is fixed and still listed,
so the lists stay honest.

Usage: check_translations.py [path to kadigaram/ios]
"""
import os
import re
import sys

LANGUAGES = ["en", "ta", "sa"]

# (language, key) pairs that are known to be missing. Empty means every key must be translated.
# tithi_ekadashi is only used by the placeholder DashboardViewModel shows before its first calculation;
# the engine itself names Ekadashi tithi_ekadhasi, which Tamil has.
KNOWN_MISSING = {("ta", "tithi_ekadashi")}

# Keys the code uses that the English file doesn't have yet.
# nakshatra_multan is the placeholder nakshatra DashboardViewModel shows before its first calculation.
KNOWN_UNDEFINED = {"nakshatra_multan"}

STRING_LINE = re.compile(r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;')
SWIFT_LITERAL = re.compile(r'"([a-z][a-z0-9]*_[a-z0-9_]+)"')


def parse_strings(path):
    entries = []
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    # Drop block comments so keys inside them don't count.
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    for number, line in enumerate(text.splitlines(), 1):
        if line.strip().startswith("//"):
            continue
        match = STRING_LINE.match(line)
        if match:
            entries.append((match.group(1), match.group(2), number))
    return entries


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..")
    resources = os.path.join(root, "Kadigaram", "Resources")
    problems = []
    warnings = []
    tables = {}

    for language in LANGUAGES:
        path = os.path.join(resources, f"{language}.lproj", "Localizable.strings")
        if not os.path.exists(path):
            problems.append(f"{language}: {path} is missing")
            continue
        entries = parse_strings(path)
        seen = {}
        for key, value, number in entries:
            if key in seen:
                problems.append(f"{language}: \"{key}\" is listed twice (lines {seen[key]} and {number})")
            seen[key] = number
            if not value.strip():
                problems.append(f"{language}: \"{key}\" has an empty translation")
        tables[language] = {key: value for key, value, _ in entries}

    english = tables.get("en", {})
    fixed_but_listed = []
    # Keys used in the Swift code.
    prefixes = sorted({key.split("_", 1)[0] + "_" for key in english})
    used = {}
    for folder in ["Kadigaram", "KadigaramWidget", "KadigaramCore/Sources", "SixPartsLib/Sources"]:
        for directory, _, files in os.walk(os.path.join(root, folder)):
            for name in files:
                if not name.endswith(".swift"):
                    continue
                path = os.path.join(directory, name)
                with open(path, encoding="utf-8") as handle:
                    for number, line in enumerate(handle, 1):
                        code_part = line.split("//", 1)[0]
                        if "print(" in code_part:
                            continue
                        for key in SWIFT_LITERAL.findall(code_part):
                            if any(key.startswith(prefix) for prefix in prefixes):
                                used.setdefault(key, f"{os.path.relpath(path, root)}:{number}")
    for key in sorted(set(used) - set(english)):
        if key in KNOWN_UNDEFINED:
            warnings.append(f"code: \"{key}\" is used at {used[key]} but isn't in the English file (known)")
        else:
            problems.append(f"code: \"{key}\" is used at {used[key]} but isn't in the English file")
    for key in sorted(KNOWN_UNDEFINED & set(english)):
        fixed_but_listed.append(f"code: \"{key}\" is in the English file now, so take it out of KNOWN_UNDEFINED")

    for language in LANGUAGES[1:]:
        table = tables.get(language, {})
        for key in sorted(english):
            missing = key not in table
            if (language, key) in KNOWN_MISSING:
                if missing:
                    warnings.append(f"{language}: \"{key}\" has no translation (known)")
                else:
                    fixed_but_listed.append(f"{language}: \"{key}\" is translated now, so take it out of KNOWN_MISSING")
            elif missing and key not in used:
                warnings.append(f"{language}: \"{key}\" has no translation, but no Swift code names it")
            elif missing:
                problems.append(f"{language}: \"{key}\" has no translation (English is \"{english[key]}\")")
        for key in sorted(set(table) - set(english)):
            warnings.append(f"{language}: \"{key}\" isn't in the English file")

    for key in sorted(set(english) - set(used)):
        warnings.append(f"en: \"{key}\" isn't named in the Swift code (unused, or built at run time)")

    print(f"Checked {len(english)} English keys against {', '.join(LANGUAGES[1:])}, "
          f"and {len(used)} keys used in the Swift code.")
    for line in warnings:
        print(f"::warning::{line}")
    for line in fixed_but_listed + problems:
        print(f"::error::{line}")
    if fixed_but_listed or problems:
        print(f"{len(problems) + len(fixed_but_listed)} problems found.")
        return 1
    print("Every key is translated.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
