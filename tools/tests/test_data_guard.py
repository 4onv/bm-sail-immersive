#!/usr/bin/env python3
"""Provenance guard: the bad fixture fails, the repo passes, arrays stay byte-identical."""
from __future__ import annotations

import json, subprocess, sys, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUARD = ROOT / "tools" / "data_guard.py"
FIXTURE = ROOT / "tools" / "tests" / "fixtures" / "missing_licence_and_unit.json"
BASE = "f44b175"

# Top-level arrays that must stay byte-for-byte identical to the base commit.
ARRAYS = {
    "data/baked/weather-analysis-2026-12-03.json": "samples",
    "data/baked/weather-climatology-2027-05-15.json": "samples",
    "data/baked/weather-forecast-2026-12-10.json": "samples",
    "data/baked/weather-reanalysis-2026-07-14.json": "samples",
    "data/leg-larochelle-60nm.json": "points",
    "data/polar/polar-estimate.json": "anchors",
    "godot/data/weather-analysis-2026-12-03.json": "samples",
    "godot/data/weather-climatology-2027-05-15.json": "samples",
    "godot/data/weather-forecast-2026-12-10.json": "samples",
    "godot/data/weather-reanalysis-2026-07-14.json": "samples",
    "godot/data/leg-larochelle-60nm.json": "points",
}


def _scan_container(text: str, start: int) -> int:
    pairs = {"[": "]", "{": "}"}
    stack: list[str] = []
    in_str = False
    esc = False
    index = start
    while index < len(text):
        char = text[index]
        if in_str:
            if esc:
                esc = False
            elif char == "\\":
                esc = True
            elif char == '"':
                in_str = False
        else:
            if char == '"':
                in_str = True
            elif char in pairs:
                stack.append(pairs[char])
            elif stack and char == stack[-1]:
                stack.pop()
                if not stack:
                    return index - start + 1
            elif char in "]}":
                raise AssertionError("mismatched JSON at %d" % index)
        index += 1
    raise AssertionError("unbalanced JSON starting at %d" % start)


def extract_json_array(text: str, key: str) -> str:
    needle = '"%s":' % key
    start = 0
    while True:
        found = text.find(needle, start)
        if found < 0:
            raise AssertionError("key %s not found" % key)
        index = found + len(needle)
        while index < len(text) and text[index] in " \t\r\n":
            index += 1
        if index < len(text) and text[index] == "[":
            return text[index:index + _scan_container(text, index)]
        start = found + len(needle)


class DataGuardTests(unittest.TestCase):
    def test_repo_files_pass(self) -> None:
        result = subprocess.run(
            [sys.executable, str(GUARD)],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("data-guard PASS", result.stdout)
        self.assertNotIn("FAIL ", result.stdout)

    def test_bad_fixture_fails_with_both_reasons(self) -> None:
        result = subprocess.run(
            [sys.executable, str(GUARD), "--file", str(FIXTURE)],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        fails = [line for line in result.stdout.splitlines() if line.startswith("FAIL ")]
        self.assertEqual(len(fails), 2, result.stdout)
        self.assertTrue(
            any("$.licence" in line and "missing required key 'licence'" in line for line in fails),
            result.stdout,
        )
        self.assertTrue(
            any("$.mystery" in line and "numeric value has no declared unit" in line for line in fails),
            result.stdout,
        )

    def test_samples_points_anchors_byte_identical_to_base(self) -> None:
        for rel, key in ARRAYS.items():
            old = subprocess.check_output(
                ["git", "show", "%s:%s" % (BASE, rel)],
                cwd=ROOT,
            )
            new = (ROOT / rel).read_bytes()
            old_text = old.decode("utf-8")
            new_text = new.decode("utf-8")
            self.assertEqual(
                extract_json_array(old_text, key),
                extract_json_array(new_text, key),
                "%s %s changed versus %s" % (rel, key, BASE),
            )
            old_doc = json.loads(old_text)
            new_doc = json.loads(new_text)
            for field, value in old_doc.items():
                if field == "units":
                    self.assertIn("units", new_doc, rel)
                    for unit_key, unit_value in value.items():
                        self.assertEqual(new_doc["units"][unit_key], unit_value, "%s units.%s" % (rel, unit_key))
                else:
                    self.assertEqual(new_doc[field], value, "%s key %s" % (rel, field))
            self.assertEqual(new_doc[key], old_doc[key], rel)

    def test_nested_baked_file_is_scanned_for_a_godot_copy(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            nested = root / "data" / "baked" / "leg-x"
            nested.mkdir(parents=True)
            (nested / "weather-a.json").write_text("{}", encoding="utf-8")
            (root / "godot" / "data").mkdir(parents=True)
            result = subprocess.run(
                [sys.executable, str(GUARD), "--root", str(root)],
                cwd=ROOT,
                capture_output=True,
                text=True,
                check=False,
            )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("godot/data/leg-x/weather-a.json", result.stdout)
        self.assertIn("missing godot/data copy", result.stdout)


if __name__ == "__main__":
    unittest.main()
