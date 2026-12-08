#!/usr/bin/env python3
"""The rejected unattributed polar CSV (peak 15.15 kn) is not in the repo or an APK.

docs/PLAN.md and docs/POLAR_SOURCES.md may name that rejected peak. This file
may name it. Any other file, and any APK member, may not.
"""
from __future__ import annotations

import argparse
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
NEEDLE = "15.15"  # rejected peak, not a speed in this repo
SKIP_DIRS = {".git", ".godot", "__pycache__"}
ALLOWED = {
    "docs/PLAN.md",
    "docs/POLAR_SOURCES.md",
    "docs/PHYSICS.md",
    "tools/tests/test_rejected_polar.py",
}
CONTEXT = ("rejected", "peaks at", "peak at", "provenance", "not reused")


def repo_hits() -> list[str]:
    found = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        rel = path.relative_to(ROOT).as_posix()
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        if NEEDLE not in text:
            continue
        if rel not in ALLOWED:
            found.append(rel)
            continue
        for n, line in enumerate(text.splitlines(), 1):
            if NEEDLE in line and not any(word in line.lower() for word in CONTEXT):
                found.append("%s:%d" % (rel, n))
    return found


def apk_hits(apk: Path) -> list[str]:
    found = []
    with zipfile.ZipFile(apk) as zf:
        for info in zf.infolist():
            if info.is_dir():
                continue
            if NEEDLE.encode("ascii") in zf.read(info):
                found.append(info.filename)
    return found


class RejectedPolarTests(unittest.TestCase):
    def test_repo_has_no_rejected_peak_outside_the_rejection_notes(self) -> None:
        self.assertEqual(repo_hits(), [])

    def test_scanner_flags_an_apk_member(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bad = Path(tmp) / "bad.apk"
            good = Path(tmp) / "good.apk"
            with zipfile.ZipFile(bad, "w") as zf:
                zf.writestr("data/polar.csv", "TWA;10\n90;" + NEEDLE + "\n")
            with zipfile.ZipFile(good, "w") as zf:
                zf.writestr("data/polar.txt", "TWA;10\n90;8.50\n")
            self.assertTrue(apk_hits(bad))
            self.assertEqual(apk_hits(good), [])


def main(argv: list[str]) -> int:
    if "--apk" in argv:
        parser = argparse.ArgumentParser()
        parser.add_argument("--apk", required=True)
        args = parser.parse_args(argv[1:])
        found = apk_hits(Path(args.apk))
        if found:
            print("rejected polar peak found in APK:")
            print("\n".join(found[:40]))
            return 1
        print("rejected polar peak absent from APK")
        return 0
    unittest.main(argv=argv)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
