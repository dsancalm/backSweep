#!/usr/bin/env python3
"""Checks that every text of the interface has a Spanish translation, and that none is left over."""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
source = "\n".join(path.read_text() for path in sorted((root / "Sources/BackSweep").glob("*.swift")))
translations = dict(
    re.findall(r'^"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";$',
               (root / "Resources/es.lproj/Localizable.strings").read_text(), re.M))

literal = r'"((?:[^"\\\n]|\\\((?:[^()]|\([^()]*\))*\)|\\.)*)"'
patterns = [
    rf'\b(?:Text|Label|Button|Picker)\(\s*{literal}',
    rf'String\(localized: {literal}',
    rf'(?:title|detail): {literal}',
    rf'case [.\w, ]+: {literal}$',
    rf'\? {literal}\s*:\s*{literal}',
]
used = set()
for pattern in patterns:
    for match in re.finditer(pattern, source, re.M):
        used.update(text for text in match.groups() if text)
# Names of SF Symbols and lone signs are not texts.
used = {text for text in used if re.search(r"[A-Za-z]", text) and not re.fullmatch(r"[a-z0-9]+(\.[a-z0-9]+)*", text)}
# Text("\(count) items") is looked up as "%lld items" and Text("\(name) free") as "%@ free".
keys = {re.sub(r"\\\((?:[^()]|\([^()]*\))*\)", "%", text) for text in used}
known = {re.sub(r"%(?:lld|@)", "%", key) for key in translations}

missing = sorted(keys - known)
unused = sorted(key for key in translations if re.sub(r"%(?:lld|@)", "%", key) not in keys
                and f'"{key}"' not in source)
sections = {"System", "User essentials", "App caches", "Browsers", "Cloud & Office", "Developer tools",
            "Apps & utilities", "Virtualization", "Application Support", "App leftovers", "Apple Silicon updates",
            "Device backups & firmware", "Large files", "Project artifacts"}
unused = [key for key in unused if key not in sections]
for key in missing:
    print(f"Without translation: {key}")
for key in unused:
    print(f"Translation without use: {key}")
sys.exit(1 if missing or unused else 0)
