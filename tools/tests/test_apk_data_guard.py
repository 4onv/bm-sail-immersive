#!/usr/bin/env python3
"""apk_data_guard: a fake listing fails when the polar or the notice is absent."""
from __future__ import annotations

import struct, subprocess, sys, tempfile, unittest, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUARD = ROOT / "tools" / "apk_data_guard.py"

# assets/data members of the debug APK from spike-ci run 47769506973
# (commit 08dba78, include_filter=""). PICO-12 did not change this preset.
# The five json files are packed. The polar .txt and LICENSES.txt are not.
OLD_PRESET_LISTING = """\
assets/.godot/global_script_class_cache.cfg
assets/data/leg-larochelle-60nm.json
assets/data/weather-analysis-2026-12-03.json
assets/data/weather-climatology-2027-05-15.json
assets/data/weather-forecast-2026-12-10.json
assets/data/weather-reanalysis-2026-07-14.json
assets/scripts/polar.gdc
"""


def _run(root: Path, extra: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(GUARD), "--root", str(root), *extra],
        check=False,
        capture_output=True,
        text=True,
    )


def _write(root: Path, rel: str, text: str = "x\n") -> None:
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _fake_data(root: Path) -> None:
    _write(root, "godot/data/cruising-cat-46-estimate.txt", "TWA\n")
    _write(root, "godot/data/LICENSES.txt", "notice\n")
    _write(root, "godot/data/leg-larochelle-60nm.json", "{}\n")
    _write(root, "godot/data/nested/extra.csv", "a;b\n")
    _write(root, "godot/data/README.md", "not a runtime data file\n")


def _pck(paths: list[str]) -> bytes:
    """Minimal unencrypted Godot PCK v2 whose directory lists `paths`."""
    entries = bytearray()
    for rel in paths:
        raw = rel.encode("utf-8")
        pad = (4 - (len(raw) % 4)) % 4
        raw += b"\x00" * pad
        entries += struct.pack("<I", len(raw))
        entries += raw
        entries += struct.pack("<QQ", 0, 0)
        entries += b"\x00" * 16
        entries += struct.pack("<I", 0)
    header = bytearray()
    header += b"GDPC"
    header += struct.pack("<5I", 2, 4, 7, 2, 0)  # version, engine, flags
    header += struct.pack("<Q", 0)  # file base
    header += struct.pack("<16I", *([0] * 16))
    header += struct.pack("<I", len(paths))
    return bytes(header) + bytes(entries)


class ApkDataGuardTests(unittest.TestCase):
    def test_fake_listing_passes_when_every_runtime_file_is_named(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _fake_data(root)
            listing = root / "listing.txt"
            listing.write_text(
                "\n".join(
                    [
                        "assets/data/cruising-cat-46-estimate.txt",
                        "res://data/LICENSES.txt",
                        "assets/data/leg-larochelle-60nm.json",
                        "data/nested/extra.csv",
                    ]
                )
                + "\n",
                encoding="utf-8",
            )
            result = _run(root, ["--listing", str(listing)])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("apk-data-guard PASS (4 files)", result.stdout)
        self.assertIn("present assets/data/cruising-cat-46-estimate.txt", result.stdout)
        self.assertIn("present assets/data/LICENSES.txt", result.stdout)
        self.assertNotIn("README.md", result.stdout)

    def test_fake_listing_fails_when_polar_txt_is_absent(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _fake_data(root)
            listing = root / "listing.txt"
            listing.write_text(
                "assets/data/LICENSES.txt\nassets/data/leg-larochelle-60nm.json\nassets/data/nested/extra.csv\n",
                encoding="utf-8",
            )
            result = _run(root, ["--listing", str(listing)])
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("apk-data-guard FAIL", result.stdout)
        self.assertIn("missing assets/data/cruising-cat-46-estimate.txt", result.stdout)
        self.assertNotIn("missing assets/data/LICENSES.txt", result.stdout)

    def test_fake_listing_fails_when_licenses_txt_is_absent(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _fake_data(root)
            listing = root / "listing.txt"
            listing.write_text(
                "assets/data/cruising-cat-46-estimate.txt\nassets/data/leg-larochelle-60nm.json\ndata/nested/extra.csv\n",
                encoding="utf-8",
            )
            result = _run(root, ["--listing", str(listing)])
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("missing assets/data/LICENSES.txt", result.stdout)
        self.assertNotIn("missing assets/data/cruising-cat-46-estimate.txt", result.stdout)

    def test_old_preset_listing_fails_on_this_repo(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            listing = Path(tmp) / "old-preset.txt"
            listing.write_text(OLD_PRESET_LISTING, encoding="utf-8")
            result = _run(ROOT, ["--listing", str(listing)])
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("missing assets/data/cruising-cat-46-estimate.txt", result.stdout)
        self.assertIn("missing assets/data/LICENSES.txt", result.stdout)
        self.assertIn("present assets/data/leg-larochelle-60nm.json", result.stdout)
        self.assertNotIn("missing assets/data/leg-larochelle-60nm.json", result.stdout)

    def test_apk_pck_member_satisfies_the_same_paths(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _fake_data(root)
            apk = root / "fake.apk"
            payload = _pck(
                [
                    "res://data/cruising-cat-46-estimate.txt",
                    "res://data/LICENSES.txt",
                    "res://data/leg-larochelle-60nm.json",
                    "res://data/nested/extra.csv",
                ]
            )
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("assets/pack.pck", payload)
                archive.writestr("lib/arm64-v8a/libgodot_android.so", b"\x00\x01")
            result = _run(root, ["--apk", str(apk)])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("apk-data-guard PASS (4 files)", result.stdout)

    def test_apk_without_polar_txt_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _fake_data(root)
            apk = root / "fake.apk"
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("assets/data/LICENSES.txt", b"notice")
                archive.writestr("assets/data/leg-larochelle-60nm.json", b"{}")
                archive.writestr("assets/data/nested/extra.csv", b"a;b")
            result = _run(root, ["--apk", str(apk)])
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("missing assets/data/cruising-cat-46-estimate.txt", result.stdout)


if __name__ == "__main__":
    unittest.main()
