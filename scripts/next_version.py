#!/usr/bin/env python3
"""Works out the next version from the titles of the pull requests merged since the last one.

Usage: next_version.py <last tag, or nothing> < titles
Prints nothing when no title asks for a release.

>>> next_version("", ["feat: first version"])
'0.1.0'
>>> next_version("v0.1.0", ["docs: fix a link", "fix(terminal): keep the cursor in place"])
'0.1.1'
>>> next_version("v0.1.9", ["fix: one thing", "feat: another"])
'0.2.0'
>>> next_version("v0.9.3", ["feat!: drop macOS 13"])
'1.0.0'
>>> next_version("v1.2.3", ["chore: update actions", "features are not a type"])
"""
import re
import sys


def next_version(last_tag, titles):
    parts = [int(part) for part in (last_tag or "v0.0.0").lstrip("v").split(".")]
    level = None
    for title in titles:
        match = re.match(r"(\w+)(?:\([^)]*\))?(!)?: ", title)
        if not match:
            continue
        kind, breaking = match.groups()
        found = 0 if breaking else {"feat": 1, "fix": 2}.get(kind)
        if found is not None:
            level = found if level is None else min(level, found)
    if level is None:
        return None
    return ".".join(str(part) for part in parts[:level] + [parts[level] + 1] + [0] * (2 - level))


if __name__ == "__main__":
    version = next_version(sys.argv[1] if len(sys.argv) > 1 else "", sys.stdin.read().splitlines())
    if version:
        print(version)
