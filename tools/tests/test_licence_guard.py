#!/usr/bin/env python3
"""Licence guard: a listed file passes; an unlisted file and a personal-use row fail."""
from __future__ import annotations

import subprocess, sys, tempfile, textwrap, unittest, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUARD = ROOT / "tools" / "licence_guard.py"



def _expected_asset_files(root: Path) -> list[Path]:
    """Asset files named by ASSETS.md, including a trailing /* glob."""
    import fnmatch
    text = (root / "ASSETS.md").read_text(encoding="utf-8")
    patterns: list[str] = []
    for line in text.splitlines():
        if not line.strip().startswith("|"):
            continue
        for part in line.split("`"):
            if part.startswith("assets/") or part.startswith("godot/assets/"):
                patterns.append(part)
    found: list[Path] = []
    for folder in ("assets", "godot/assets"):
        base = root / folder
        if not base.is_dir():
            continue
        for path in base.rglob("*"):
            if not path.is_file():
                continue
            rel = path.relative_to(root).as_posix()
            if any(fnmatch.fnmatch(rel, pat) or rel == pat for pat in patterns):
                found.append(path)
    return found


def _run(root: Path, extra: list[str] | None = None) -> subprocess.CompletedProcess[str]:
    command = [sys.executable, str(GUARD), "--root", str(root)]
    if extra:
        command.extend(extra)
    return subprocess.run(
        command,
        check=False,
        capture_output=True,
        text=True,
    )


def _fixture_apk(path: Path) -> None:
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr("lib/arm64-v8a/libpresent.so", b"present")
        archive.writestr("lib/arm64-v8a/libmissing.so", b"missing")
        archive.writestr("META-INF/com.example_example.version", b"1.2.3\n")
        archive.writestr("META-INF/nested/ignored.version", b"9\n")
        archive.writestr("assets/note.txt", b"not a component")


def _write(root: Path, rel: str, text: str = "x\n") -> None:
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _assets_md(rows: list[tuple[str, str]]) -> str:
    lines = ["| Asset | Licence |", "| --- | --- |"]
    for path, licence in rows:
        lines.append("| `%s` | %s |" % (path, licence))
    return "\n".join(lines) + "\n"


class LicenceGuardTests(unittest.TestCase):
    def test_listed_file_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/listed.png")
            _write(root, "ASSETS.md", _assets_md([("assets/listed.png", "CC0")]))
            result = _run(root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("licence-guard PASS (1 files)", result.stdout)

    def test_unlisted_file_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/listed.png")
            _write(root, "assets/unlisted.png")
            _write(root, "ASSETS.md", _assets_md([("assets/listed.png", "CC0")]))
            result = _run(root)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("licence-guard FAIL", result.stdout)
        self.assertIn("assets/unlisted.png: not listed in ASSETS.md", result.stdout)
        self.assertNotIn("assets/listed.png", result.stdout)

    def test_free_for_personal_use_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/personal.png")
            _write(root, "ASSETS.md", _assets_md([("assets/personal.png", "free for personal use")]))
            result = _run(root)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("assets/personal.png: free for personal use", result.stdout)

    def test_missing_asset_folders_pass_with_zero_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "ASSETS.md", _assets_md([]))
            result = _run(root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("licence-guard PASS (0 files)", result.stdout)

    def test_folder_glob_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/tex/a.png")
            _write(root, "ASSETS.md", _assets_md([("assets/tex/**", "CC0")]))
            result = _run(root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("PASS", result.stdout)

    def test_godot_assets_unlisted_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "godot/assets/hull.png")
            _write(root, "ASSETS.md", _assets_md([]))
            result = _run(root)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("godot/assets/hull.png: not listed in ASSETS.md", result.stdout)

    def test_mit_rejected_for_texture_and_allowed_for_shader(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/tex/a.png")
            _write(root, "ASSETS.md", _assets_md([("assets/tex/a.png", "MIT")]))
            denied = _run(root)
        self.assertEqual(denied.returncode, 1, denied.stdout + denied.stderr)
        self.assertIn("MIT is only allowed for code and shaders", denied.stdout)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "godot/assets/ocean.gdshader")
            _write(root, "ASSETS.md", _assets_md([("godot/assets/ocean.gdshader", "MIT")]))
            allowed = _run(root)
        self.assertEqual(allowed.returncode, 0, allowed.stdout + allowed.stderr)

    def test_home_made_apache_passes(self) -> None:
        table = textwrap.dedent(
            """\
            | Asset | Origin | Licence |
            | --- | --- | --- |
            | `assets/listed.png` | built here | CC0 (home-made) |
            | `godot/assets/tools/bake.py` | home-made | Apache-2.0 (home-made) |
            """
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/listed.png")
            _write(root, "godot/assets/tools/bake.py")
            _write(root, "ASSETS.md", table)
            result = _run(root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("licence-guard PASS", result.stdout)

    def test_third_party_apache_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/vendor.py")
            _write(root, "ASSETS.md", _assets_md([("assets/vendor.py", "Apache-2.0 (third-party)")]))
            result = _run(root)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("assets/vendor.py", result.stdout)
        self.assertIn("third-party licence is not allowed", result.stdout)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "assets/plain.py")
            _write(root, "ASSETS.md", _assets_md([("assets/plain.py", "Apache-2.0")]))
            bare = _run(root)
        self.assertEqual(bare.returncode, 1, bare.stdout + bare.stderr)
        self.assertIn("Apache-2.0 is only allowed for a home-made asset", bare.stdout)

    def test_repository_tree_passes(self) -> None:
        result = _run(ROOT)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        listed = sum(
            1
            for folder in ("assets", "godot/assets")
            if (ROOT / folder).is_dir()
            for path in (ROOT / folder).rglob("*")
            if path.is_file()
        )
        # Expected files come from ASSETS.md, not a fixed count of the two
        # CC0 sky files. A later CC0 row is accepted when its files are listed.
        expected = _expected_asset_files(ROOT)
        self.assertEqual(listed, len(expected))
        self.assertIn("licence-guard PASS (%d files)" % listed, result.stdout)

    def test_apk_missing_entry_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            apk = root / "fixture.apk"
            _fixture_apk(apk)
            _write(
                root,
                "THIRD_PARTY_LICENSES",
                "apk: `lib/arm64-v8a/libpresent.so`\n",
            )
            result = _run(root, ["--apk", str(apk)])
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("licence-guard apk FAIL", result.stdout)
        self.assertIn(
            "lib/arm64-v8a/libmissing.so: not listed in THIRD_PARTY_LICENSES",
            result.stdout,
        )
        self.assertIn(
            "META-INF/com.example_example.version: not listed in THIRD_PARTY_LICENSES",
            result.stdout,
        )
        self.assertNotIn("libpresent.so: not listed", result.stdout)
        self.assertNotIn("ignored.version", result.stdout)
        self.assertNotIn("assets/note.txt", result.stdout)

    def test_apk_listed_entries_pass(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            apk = root / "fixture.apk"
            _fixture_apk(apk)
            _write(
                root,
                "THIRD_PARTY_LICENSES",
                "\n".join(
                    [
                        "lib/arm64-v8a/libpresent.so",
                        "lib/arm64-v8a/libmissing.so",
                        "META-INF/com.example_example.version",
                    ]
                )
                + "\n",
            )
            result = _run(root, ["--apk", str(apk)])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("licence-guard apk PASS (3 components)", result.stdout)


if __name__ == "__main__":
    unittest.main()
