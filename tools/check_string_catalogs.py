#!/usr/bin/env python3
"""Check that every string of the catalogs has a reviewed English value.

French is the source language: a key is its own French text. English is the
other language the app ships (#1667), and a key without a translated English
value shows its French to an English reader. Nothing checked that: nine
strings reached main that way (#1668).

Every entry of every `Localizable.xcstrings` and `AppShortcuts.xcstrings`
must carry an English value in the « translated » state, in each of its
plural or device variations, unless it is marked `shouldTranslate: false`
(a figure, a unit, a name). The `InfoPlist.xcstrings` have their own check,
`check_infoplist_strings.py`.

What this cannot see: a string of the code that was never extracted into a
catalog. Xcode adds it when the app is built on a Mac; a string written on
another machine has to be added by hand.

Usage: tools/check_string_catalogs.py
"""

import json
import subprocess
import sys
from pathlib import Path

NAMES = ("Localizable.xcstrings", "AppShortcuts.xcstrings")


def units(localization: dict) -> list[dict]:
    """The string units of a localization, through its variations."""
    if "stringUnit" in localization:
        return [localization["stringUnit"]]
    found = []
    for variation in localization.get("variations", {}).values():
        for case in variation.values():
            found.extend(units(case))
    return found


def catalog_errors(path: Path) -> list[str]:
    errors = []
    strings = json.loads(path.read_text(encoding="utf-8"))["strings"]
    for key, entry in strings.items():
        if entry.get("shouldTranslate") is False:
            continue
        english = entry.get("localizations", {}).get("en", {})
        found = units(english)
        for substitution in english.get("substitutions", {}).values():
            found.extend(units(substitution))
        if not found:
            errors.append(f"{path}: « {key} » has no English value")
        for unit in found:
            if not unit.get("value", "").strip():
                errors.append(f"{path}: « {key} » has an empty English value")
            elif unit.get("state") != "translated":
                errors.append(f"{path}: « {key} » (en) is « {unit.get('state')} », not « translated »")
    return errors


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    tracked = subprocess.run(
        ["git", "ls-files", *(f"*{name}" for name in NAMES)],
        cwd=root,
        check=True,
        capture_output=True,
        text=True,
    ).stdout.split("\n")
    catalogs = [Path(line) for line in tracked if line]
    if not catalogs:
        print("No string catalog found", file=sys.stderr)
        return 1
    errors = [error for catalog in catalogs for error in catalog_errors(root / catalog)]
    for error in errors:
        print(error, file=sys.stderr)
    if errors:
        return 1
    print(f"String catalogs OK: {len(catalogs)} catalogs, English complete")
    return 0


if __name__ == "__main__":
    sys.exit(main())
