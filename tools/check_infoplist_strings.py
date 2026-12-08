#!/usr/bin/env python3
"""Check that every Info.plist string has a reviewed French and English value.

The permission prompts (Santé, position, mouvements, Bluetooth) come from the
targets' Info.plist, translated by their `InfoPlist.xcstrings`. The string
catalog compiler leaves out every value still in the « new » state, the source
language included: with the French marked « new », no fr.lproj was built, the
bundle's only localization was English, and a French watch asked for its
location in English (issue #951). Every entry must therefore carry a French
and an English value in the « translated » state.

With a build products directory, it also compares, in each app and extension
built there, the French the bundle ships with the Info.plist it was compiled
from: the catalog's French is shown in place of the manifest's, so a manifest
string reworded without its catalog would be lost (macOS only, uses plutil).

Usage: tools/check_infoplist_strings.py [build_products_dir]
"""

import json
import subprocess
import sys
from pathlib import Path

LANGUAGES = ("fr", "en")


def catalog_errors(path: Path) -> list[str]:
    errors = []
    strings = json.loads(path.read_text(encoding="utf-8"))["strings"]
    for key, entry in strings.items():
        localizations = entry.get("localizations", {})
        for language in LANGUAGES:
            unit = localizations.get(language, {}).get("stringUnit", {})
            if not unit.get("value", "").strip():
                errors.append(f"{path}: {key} has no {language} value")
            elif unit.get("state") != "translated":
                errors.append(
                    f"{path}: {key} ({language}) is « {unit.get('state')} », "
                    "not « translated »: the build leaves it out"
                )
    return errors


def plist_as_dict(path: Path) -> dict:
    output = subprocess.run(
        ["plutil", "-convert", "json", "-o", "-", str(path)],
        check=True,
        capture_output=True,
    ).stdout
    return json.loads(output)


def bundle_errors(bundle: Path) -> list[str]:
    french = bundle / "fr.lproj" / "InfoPlist.strings"
    if not (bundle / "en.lproj" / "InfoPlist.strings").exists():
        return []
    if not french.exists():
        return [f"{bundle}: no fr.lproj/InfoPlist.strings"]
    info = plist_as_dict(bundle / "Info.plist")
    return [
        f"{bundle}: {key} in French differs from its Info.plist source"
        for key, value in plist_as_dict(french).items()
        if key in info and info[key] != value
    ]


def main() -> int:
    errors = []
    for path in sorted(Path(".").glob("*/Resources/InfoPlist.xcstrings")):
        errors += catalog_errors(path)
    if len(sys.argv) > 1:
        products = Path(sys.argv[1])
        for bundle in sorted([*products.rglob("*.app"), *products.rglob("*.appex")]):
            errors += bundle_errors(bundle)
    for error in errors:
        print(f"error: {error}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
