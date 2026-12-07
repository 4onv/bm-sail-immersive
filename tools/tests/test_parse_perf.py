#!/usr/bin/env python3
"""parse_perf: synthetic fixture, n/a stays n/a, budget rows from docs/PLAN.md."""
from __future__ import annotations

import importlib.util
import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PARSER = ROOT / "tools" / "parse_perf.py"
FIXTURE = ROOT / "tools" / "tests" / "fixtures" / "synthetic_perf_log.txt"
PROBE = ROOT / "godot" / "scripts" / "perf_probe.gd"
PRESETS = ROOT / "godot" / "export_presets.cfg"


def _load():
    spec = importlib.util.spec_from_file_location("parse_perf", PARSER)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


PARSE = _load()


def _line(**kwargs: str) -> str:
    fields = {
        "window_s": "5.000",
        "frames": "100",
        "avg_fps": "20.000",
        "avg_frame_ms": "50.000",
        "p95_frame_ms": "40.000",
        "max_frame_ms": "60.000",
        "draw_calls": "10",
        "primitives": "20",
        "static_memory_bytes": "100",
        "xr_active": "yes",
        "refresh_hz": "72",
    }
    fields.update(kwargs)
    body = " ".join("%s=%s" % (key, fields[key]) for key in PARSE.FIELDS)
    return "bmsail-perf: " + body


class ParsePerfTests(unittest.TestCase):
    def test_fixture_is_synthetic_and_recomputes_average(self) -> None:
        text = FIXTURE.read_text(encoding="utf-8")
        payload = PARSE.build(text, FIXTURE.name)
        self.assertTrue(payload["synthetic"])
        self.assertEqual(payload["sample_count"], 2)
        self.assertTrue(FIXTURE.name.startswith("synthetic_"))
        rows = {row["metric"]: row["result"] for row in payload["rows"]}
        # 300 + 150 frames over 5 + 5 s. The second line's avg_fps=999 is not reused.
        self.assertEqual(rows["avg_fps"], "45.000")
        # Window p95 values are 20 and 40. The session figure is their maximum.
        self.assertEqual(rows["p95_frame_ms"], "40.000")
        p95_row = next(row for row in payload["rows"] if row["metric"] == "p95_frame_ms")
        self.assertIn("upper bound", p95_row["notes"])
        self.assertEqual(rows["max_frame_ms"], "48.000")
        self.assertEqual(rows["draw_calls"], "n/a")
        self.assertEqual(rows["triangles"], "n/a")
        self.assertEqual(rows["duration_s"], "10.000")
        md = PARSE.render_markdown(payload, True)
        self.assertIn("Synthetic fixture. Not a measurement.", md)
        self.assertNotIn("emulator measurement.", md.split("Budget", 1)[0])
        by_check = {row["check"]: row["result"] for row in payload["budget"]}
        self.assertEqual(by_check["avg_fps_ge_30"], "PASS")
        self.assertEqual(by_check["p95_frame_ms_lt_50"], "PASS")
        self.assertEqual(by_check["duration_covers_2min"], "FAIL")
        self.assertEqual(by_check["anr"], "n/a")
        self.assertEqual(by_check["crash_buffer"], "n/a")
        self.assertEqual(by_check["draw_calls"], "n/a")
        self.assertEqual(by_check["triangles"], "n/a")

    def test_single_window_budget_pass_and_fail(self) -> None:
        passing = _line(window_s="120.000", frames="3600", avg_fps="1.000", p95_frame_ms="49.000", max_frame_ms="40.000")
        payload = PARSE.build(passing + "\n", "device.log")
        self.assertFalse(payload["synthetic"])
        rows = {row["metric"]: row["result"] for row in payload["rows"]}
        self.assertEqual(rows["avg_fps"], "30.000")
        self.assertEqual(rows["p95_frame_ms"], "49.000")
        p95_row = next(row for row in payload["rows"] if row["metric"] == "p95_frame_ms")
        self.assertIn("upper bound", p95_row["notes"])
        self.assertEqual(rows["max_frame_ms"], "40.000")
        self.assertEqual(rows["duration_s"], "120.000")
        by_check = {row["check"]: row["result"] for row in payload["budget"]}
        self.assertEqual(by_check["avg_fps_ge_30"], "PASS")
        self.assertEqual(by_check["p95_frame_ms_lt_50"], "PASS")
        self.assertEqual(by_check["duration_covers_2min"], "PASS")
        failing = _line(window_s="120.000", frames="3599", p95_frame_ms="50.000")
        bad = PARSE.build(failing + "\n", "device.log")
        bad_rows = {row["metric"]: row["result"] for row in bad["rows"]}
        self.assertEqual(bad_rows["avg_fps"], "29.992")
        checks = {row["check"]: row["result"] for row in bad["budget"]}
        self.assertEqual(checks["avg_fps_ge_30"], "FAIL")
        self.assertEqual(checks["p95_frame_ms_lt_50"], "FAIL")

    def test_session_p95_upper_bound_pass_undecidable_and_fail(self) -> None:
        def row_and_decision(text: str) -> tuple[dict[str, str], str]:
            payload = PARSE.build(text, "device.log")
            row = next(item for item in payload["rows"] if item["metric"] == "p95_frame_ms")
            decision = next(item["result"] for item in payload["budget"] if item["check"] == "p95_frame_ms_lt_50")
            return row, decision

        # PASS: both windows are under 50 ms, so the max is too.
        passed, decision = row_and_decision(
            _line(p95_frame_ms="20.000") + "\n" + _line(p95_frame_ms="49.000") + "\n"
        )
        self.assertEqual(passed["result"], "49.000")
        self.assertIn("upper bound", passed["notes"])
        self.assertEqual(decision, "PASS")

        # Undecidable: the bound is 60 ms, and one window is under 50 ms.
        mixed, decision = row_and_decision(
            _line(p95_frame_ms="40.000") + "\n" + _line(p95_frame_ms="60.000") + "\n"
        )
        self.assertEqual(mixed["result"], "60.000")
        self.assertIn("upper bound", mixed["notes"])
        self.assertEqual(decision, "n/a")

        # FAIL: every window p95 is at least 50 ms.
        failed, decision = row_and_decision(
            _line(p95_frame_ms="50.000") + "\n" + _line(p95_frame_ms="75.000") + "\n"
        )
        self.assertEqual(failed["result"], "75.000")
        self.assertIn("upper bound", failed["notes"])
        self.assertEqual(decision, "FAIL")

        # A missing window p95 is not treated as 0, and the bound stays n/a.
        missing, decision = row_and_decision(
            _line(p95_frame_ms="10.000") + "\n" + _line(p95_frame_ms="n/a") + "\n"
        )
        self.assertEqual(missing["result"], "n/a")
        self.assertEqual(decision, "n/a")

    def test_missing_token_is_na_not_zero(self) -> None:
        text = "bmsail-perf: window_s=5.000 frames=n/a avg_fps=12.000 p95_frame_ms=n/a max_frame_ms=n/a draw_calls=n/a primitives=n/a static_memory_bytes=n/a xr_active=n/a refresh_hz=n/a\n"
        payload = PARSE.build(text, "device.log")
        rows = {row["metric"]: row["result"] for row in payload["rows"]}
        self.assertEqual(rows["avg_fps"], "n/a")
        self.assertEqual(rows["duration_s"], "5.000")
        self.assertNotEqual(rows["avg_fps"], "0.000")
        missing_window = _line(window_s="n/a", frames="10", avg_fps="99.000")
        missing = PARSE.build(missing_window + "\n", "device.log")
        missing_rows = {row["metric"]: row["result"] for row in missing["rows"]}
        self.assertEqual(missing_rows["avg_fps"], "n/a")
        self.assertEqual(missing_rows["duration_s"], "n/a")
        zero_window = _line(window_s="0.000", frames="10")
        zero = PARSE.build(zero_window + "\n", "device.log")
        zero_rows = {row["metric"]: row["result"] for row in zero["rows"]}
        self.assertEqual(zero_rows["duration_s"], "n/a")
        self.assertEqual(zero_rows["avg_fps"], "n/a")

    def test_empty_log(self) -> None:
        payload = PARSE.build("no perf lines\n", "device.log")
        self.assertEqual(payload["sample_count"], 0)
        for row in payload["rows"]:
            if row["metric"] != "triangles":
                self.assertEqual(row["result"], "n/a")
            else:
                self.assertEqual(row["result"], "n/a")
        for row in payload["budget"]:
            self.assertEqual(row["result"], "n/a")

    def test_cli_fixture_and_missing_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "out.json"
            result = subprocess.run(
                [sys.executable, str(PARSER), str(FIXTURE), "--budget", "--json", str(out)],
                check=False,
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Synthetic fixture. Not a measurement.", result.stdout)
            self.assertIn("| Average fps | 45.000 |", result.stdout)
            self.assertIn("| 95p frame time upper bound (ms) | 40.000 |", result.stdout)
            self.assertIn("upper bound:", result.stdout)
            self.assertIn("| p95_frame_ms_lt_50 | PASS |", result.stdout)
            self.assertIn("| anr | n/a |", result.stdout)
            self.assertIn("| crash_buffer | n/a |", result.stdout)
            saved = json.loads(out.read_text(encoding="utf-8"))
            self.assertTrue(saved["synthetic"])
            self.assertEqual(saved["source"], "synthetic_perf_log.txt")
        missing = subprocess.run(
            [sys.executable, str(PARSER), str(ROOT / "tools" / "tests" / "fixtures" / "synthetic_missing_perf.txt")],
            check=False,
            capture_output=True,
            text=True,
        )
        self.assertEqual(missing.returncode, 2)
        self.assertIn("parse_perf FAIL", missing.stderr)

    def test_non_synthetic_name_is_not_labelled_fixture(self) -> None:
        payload = PARSE.build(_line() + "\n", "logcat.txt")
        md = PARSE.render_markdown(payload, False)
        self.assertNotIn("Synthetic fixture", md)
        self.assertNotIn("Not a measurement.", md)

    def test_overlay_is_debug_only_and_no_release_preset(self) -> None:
        text = PROBE.read_text(encoding="utf-8")
        attach = text.split("func _attach_debug_overlay", 1)[1].split("\nfunc ", 1)[0]
        self.assertIn("OS.is_debug_build()", attach)
        self.assertLess(attach.find("OS.is_debug_build()"), attach.find("Label3D.new()"))
        self.assertNotIn("CanvasLayer", text)
        self.assertNotIn("Control.new()", text)
        self.assertNotIn("get_frames_per_second", text)
        cfg = PRESETS.read_text(encoding="utf-8")
        headers = re.findall(r"(?m)^\[preset\.\d+\]$", cfg)
        self.assertEqual(headers, ["[preset.0]"])
        self.assertIn('name="Android PICO (debug)"', cfg)
        self.assertNotIn("[preset.1]", cfg)


if __name__ == "__main__":
    unittest.main()
