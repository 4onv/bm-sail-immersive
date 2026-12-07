#!/usr/bin/env python3
"""The generated Godot notice matches THIRD_PARTY_LICENSES."""
from __future__ import annotations

import subprocess, sys, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools" / "build_licence_notice.py"


class BuildLicenceNoticeTests(unittest.TestCase):
    def test_committed_file_matches_source(self) -> None:
        result = subprocess.run(
            [sys.executable, str(SCRIPT), "--check"],
            check=False,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("build-licence-notice PASS", result.stdout)


if __name__ == "__main__":
    unittest.main()
