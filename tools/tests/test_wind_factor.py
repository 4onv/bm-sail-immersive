#!/usr/bin/env python3
"""Fail if godot/ or tools/ applies 1.05 to the wind.

Whitelist (layout lengths, not wind):

- godot/scripts/cockpit_layout.gd — BRIDGEDECK_CENTER_Y_M is 1.05 m, and the
  comment that the top is that centre plus half of 0.25 m. docs/COCKPIT-LAYOUT.md
  calls this an estimate layout height.
- godot/tests/selftest.gd — the bridgedeck position Vector3(0.0, 1.05, 0.4)
  checks that same layout height.

A multiply by 1.05, or the token on a line that also names wind, tws, or
ERA5, fails even in those files. This scanner file is not scanned: it holds
the token as the pattern under test.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCAN_ROOTS = (ROOT / "godot", ROOT / "tools")
EXTS = {".gd", ".py", ".sh", ".cfg", ".yml", ".yaml", ".gdshader", ".shader"}
SELF = Path(__file__).resolve()
MULTIPLY = re.compile(r"\*\s*1\.05\b|\b1\.05\s*\*")
WIND = re.compile(r"(?i)wind|tws|era5")
TOKEN = "1.05"


def _allowed(rel: str, line: str) -> bool:
    if TOKEN not in line:
        return True
    if MULTIPLY.search(line) or WIND.search(line):
        return False
    if rel == "godot/scripts/cockpit_layout.gd" and (
        "BRIDGEDECK" in line or "center 1.05" in line
    ):
        return True
    if rel == "godot/tests/selftest.gd" and "Bridgedeck" in line and "Vector3" in line:
        return True
    return False


def hits() -> list[str]:
    found = []
    for root in SCAN_ROOTS:
        for path in sorted(root.rglob("*")):
            if not path.is_file() or path.suffix.lower() not in EXTS:
                continue
            if path.resolve() == SELF:
                continue
            if any(part in {".godot", "__pycache__"} for part in path.parts):
                continue
            text = path.read_text(encoding="utf-8")
            rel = path.relative_to(ROOT).as_posix()
            for n, line in enumerate(text.splitlines(), 1):
                if TOKEN in line and not _allowed(rel, line):
                    found.append("%s:%d: %s" % (rel, n, line.strip()))
    return found


class WindFactorTests(unittest.TestCase):
    def test_no_wind_factor_in_godot_or_tools(self) -> None:
        found = hits()
        self.assertEqual(found, [], "1.05 applied outside the layout whitelist:\n" + "\n".join(found))

    def test_new_physics_files_do_not_contain_the_token(self) -> None:
        for rel in ("godot/scripts/boat_physics.gd", "godot/scripts/main.gd"):
            text = (ROOT / rel).read_text(encoding="utf-8")
            self.assertNotIn(TOKEN, text, rel)


if __name__ == "__main__":
    unittest.main()
