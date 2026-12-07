#!/usr/bin/env python3
"""main.gd must not invent a swell period or direction for a missing sample."""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "godot" / "scripts"
MAIN = SCRIPTS / "main.gd"
SEA = SCRIPTS / "sea_state.gd"

# The old fallbacks, matched as source text (spacing included).
FORBIDDEN = ("7.0 if is_nan", "270.0 if is_nan")


class SeaStateLiteralTests(unittest.TestCase):
    def test_main_gd_has_no_invented_swell_fallbacks(self) -> None:
        text = MAIN.read_text(encoding="utf-8")
        for literal in FORBIDDEN:
            self.assertNotIn(literal, text)

    def test_no_script_reintroduces_the_fallbacks(self) -> None:
        for path in sorted(SCRIPTS.glob("*.gd")):
            text = path.read_text(encoding="utf-8")
            for literal in FORBIDDEN:
                self.assertNotIn(literal, text, "%s still contains %r" % (path.name, literal))

    def test_hud_absent_labels_are_present(self) -> None:
        text = SEA.read_text(encoding="utf-8")
        self.assertIn("Sea state: data absent", text)
        self.assertIn("État de la mer : données absentes", text)

    def test_period_division_is_guarded(self) -> None:
        text = MAIN.read_text(encoding="utf-8")
        needle = "TAU * scene_t / per"
        self.assertIn(needle, text)
        window = text[: text.index(needle)][-400:]
        self.assertIn("is_finite(per)", window)
        self.assertIn("per <= 0.0", window)


if __name__ == "__main__":
    unittest.main()
