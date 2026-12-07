#!/usr/bin/env python3
"""Fail if a file under assets/ or godot/assets/ has no allowed licence row.

Python 3.12 stdlib only. Every file under those trees must match a row of
ASSETS.md by relative path (from the repo root) or by a folder glob on that
row. The row's licence cell must name one of:

  CC0
  home-made (also spelled homemade)
  Apache-2.0 only when that same row also marks the asset home-made
  MIT, and only when the file is code or a shader

ASSETS.md records that mark in the licence column, as in "CC0 (home-made)"
or "Apache-2.0 (home-made)"; "home-made" in another column of the row counts
too. A third-party Apache-2.0 row, including "Apache-2.0 (third-party)",
fails, as does any other non-CC0 third-party licence. "free for personal
use" is never accepted, even if the same cell also says CC0. Missing asset
folders are not an error: the run PASSes with "0 files". Exit 1 prints one
line per offending file.

Optional --apk also fails when a lib/ native library (*.so) or a top-level
META-INF/*.version member has no verbatim path in THIRD_PARTY_LICENSES.
"""
from __future__ import annotations

import argparse, re, sys, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

ASSET_DIRS = ("assets", "godot/assets")

# MIT is restricted to code and shaders. Other allowed licences cover any file.
CODE_OR_SHADER = frozenset({
    ".c", ".cc", ".cpp", ".cs", ".gd", ".glsl", ".h", ".hpp", ".inc",
    ".java", ".js", ".kt", ".py", ".rs", ".shader", ".ts",
    ".gdshader", ".gdshaderinc",
})

_DISALLOWED = re.compile(r"free\s+for\s+personal\s+use", re.IGNORECASE)
_CC0 = re.compile(r"\bCC0\b", re.IGNORECASE)
_HOME_MADE = re.compile(r"home[\s-]?made", re.IGNORECASE)
_APACHE = re.compile(r"\bApache[\s-]?2(?:\.0)?\b", re.IGNORECASE)
_THIRD_PARTY = re.compile(r"third[\s-]?party", re.IGNORECASE)
_MIT = re.compile(r"\bMIT\b")
_SEPARATOR = re.compile(r":?-{3,}:?")
_TOKEN = re.compile(
    r"`([^`]+)`|(?<![\w./])((?:godot/assets|assets)/[^\s`|),;]+)"
)


def _clean(token: str) -> str:
    text = token.strip().strip("`").replace("\\", "/")
    if text.startswith("./"):
        text = text[2:]
    return text.rstrip(").,;:")


def _is_asset_pattern(pattern: str) -> bool:
    if pattern.startswith("**/"):
        return True
    return (
        pattern == "assets"
        or pattern.startswith("assets/")
        or pattern == "godot/assets"
        or pattern.startswith("godot/assets/")
    )


def _glob_match(pattern: str, path: str) -> bool:
    parts: list[str] = []
    index = 0
    while index < len(pattern):
        if pattern.startswith("**/", index):
            parts.append("(?:.*/)?")
            index += 3
        elif pattern.startswith("**", index):
            parts.append(".*")
            index += 2
        elif pattern[index] == "*":
            parts.append("[^/]*")
            index += 1
        elif pattern[index] == "?":
            parts.append("[^/]")
            index += 1
        else:
            parts.append(re.escape(pattern[index]))
            index += 1
    return re.fullmatch("".join(parts), path) is not None


def _matches(pattern: str, rel: str) -> bool:
    if pattern.endswith("/") and "*" not in pattern and "?" not in pattern:
        return rel.startswith(pattern)
    if "*" in pattern or "?" in pattern:
        return _glob_match(pattern, rel)
    return pattern == rel


def _patterns(cell: str) -> list[str]:
    found: list[str] = []
    for match in _TOKEN.finditer(cell):
        token = _clean(match.group(1) if match.group(1) is not None else match.group(2))
        if token and _is_asset_pattern(token) and token not in found:
            found.append(token)
    return found


def _cells(line: str) -> list[str]:
    return [part.strip() for part in line.strip().strip("|").split("|")]


def _separator(cells: list[str]) -> bool:
    useful = [cell for cell in cells if cell]
    return bool(useful) and all(_SEPARATOR.fullmatch(cell.replace(" ", "")) for cell in useful)


def licence_rows(text: str) -> list[tuple[list[str], str, str]]:
    rows: list[tuple[list[str], str, str]] = []
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped.startswith("|"):
            continue
        cells = _cells(stripped)
        if not cells or _separator(cells):
            continue
        patterns: list[str] = []
        for cell in cells:
            for pattern in _patterns(cell):
                if pattern not in patterns:
                    patterns.append(pattern)
        if patterns:
            rows.append((patterns, cells[-1], " | ".join(cells)))
    return rows


def _specificity(pattern: str) -> tuple[int, int]:
    glob = "*" in pattern or "?" in pattern or pattern.endswith("/")
    return (0 if glob else 1, len(pattern))


def _licence_failure(cell: str, rel: str, row_text: str) -> str | None:
    # CC0 stays allowed for a third-party file (CC0 is the permitted
    # third-party licence). Apache-2.0 is the repo's code licence and is
    # accepted for an asset only when the row also marks it home-made.
    if _DISALLOWED.search(row_text):
        return "free for personal use"
    if _CC0.search(cell):
        return None
    if _THIRD_PARTY.search(row_text):
        return "third-party licence is not allowed"
    if _APACHE.search(cell):
        if _HOME_MADE.search(row_text):
            return None
        return "Apache-2.0 is only allowed for a home-made asset"
    if _HOME_MADE.search(cell):
        return None
    if _MIT.search(cell):
        if Path(rel).suffix.lower() in CODE_OR_SHADER:
            return None
        return "MIT is only allowed for code and shaders"
    shown = " ".join(cell.split())
    return "licence not allowed (%s)" % shown


def _offending(rel: str, rows: list[tuple[list[str], str, str]]) -> str | None:
    best: tuple[tuple[int, int], str, str] | None = None
    for patterns, cell, row_text in rows:
        for pattern in patterns:
            if not _matches(pattern, rel):
                continue
            rank = _specificity(pattern)
            if best is None or rank > best[0]:
                best = (rank, cell, row_text)
    if best is None:
        return "%s: not listed in ASSETS.md" % rel
    reason = _licence_failure(best[1], rel, best[2])
    if reason is None:
        return None
    return "%s: %s" % (rel, reason)


def asset_files(root: Path) -> list[Path]:
    found: list[Path] = []
    for folder in ASSET_DIRS:
        base = root / folder
        if not base.is_dir():
            continue
        for path in base.rglob("*"):
            if path.is_file():
                found.append(path)
    found.sort()
    return found


def evaluate_assets(root: Path) -> tuple[int, list[str]]:
    files = asset_files(root)
    if not files:
        return 0, ["licence-guard PASS (0 files)"]
    assets_md = root / "ASSETS.md"
    rows: list[tuple[list[str], str, str]] = []
    if assets_md.is_file():
        rows = licence_rows(assets_md.read_text(encoding="utf-8"))
    offenders: list[str] = []
    for path in files:
        rel = path.relative_to(root).as_posix()
        problem = _offending(rel, rows)
        if problem:
            offenders.append(problem)
    if offenders:
        return 1, ["licence-guard FAIL (%d file(s)):" % len(offenders), *offenders]
    return 0, ["licence-guard PASS (%d files)" % len(files)]


def apk_members(apk: Path) -> list[str]:
    """Native libraries and top-level META-INF version files inside an APK."""
    found: list[str] = []
    with zipfile.ZipFile(apk) as archive:
        for name in archive.namelist():
            if name.endswith("/"):
                continue
            native = name.startswith("lib/") and name.endswith(".so")
            version = (
                name.startswith("META-INF/")
                and name.count("/") == 1
                and name.endswith(".version")
            )
            if native or version:
                found.append(name)
    found.sort()
    return found


def evaluate_apk(root: Path, apk: Path) -> tuple[int, list[str]]:
    if not apk.is_file():
        return 1, ["licence-guard apk FAIL: APK not found: %s" % apk]
    try:
        members = apk_members(apk)
    except zipfile.BadZipFile:
        return 1, ["licence-guard apk FAIL: not a zip: %s" % apk]
    notice_path = root / "THIRD_PARTY_LICENSES"
    notice = ""
    if notice_path.is_file():
        notice = notice_path.read_text(encoding="utf-8")
    missing = [name for name in members if name not in notice]
    if missing:
        lines = ["licence-guard apk FAIL (%d component(s)):" % len(missing)]
        lines.extend("%s: not listed in THIRD_PARTY_LICENSES" % name for name in missing)
        return 1, lines
    return 0, ["licence-guard apk PASS (%d components)" % len(members)]


def evaluate(root: Path, apk: Path | None = None) -> tuple[int, list[str]]:
    code, lines = evaluate_assets(root)
    if apk is None:
        return code, lines
    apk_code, apk_lines = evaluate_apk(root, apk)
    return (code or apk_code), lines + apk_lines


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Check asset licences in ASSETS.md and, with --apk, APK components"
    )
    parser.add_argument("--root", default=str(ROOT), help="repository root (default: this repo)")
    parser.add_argument(
        "--apk",
        default=None,
        help="debug APK; fail if a lib/*.so or META-INF/*.version member is absent from THIRD_PARTY_LICENSES",
    )
    args = parser.parse_args(argv)
    apk = Path(args.apk).resolve() if args.apk else None
    code, lines = evaluate(Path(args.root).resolve(), apk)
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main())
