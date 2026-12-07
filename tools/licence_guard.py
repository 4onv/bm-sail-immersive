#!/usr/bin/env python3
"""Fail if a file under assets/ or godot/assets/ has no allowed licence row.

Python 3.12 stdlib only. Every file under those trees must match a row of
ASSETS.md by relative path (from the repo root) or by a folder glob on that
row. The row's licence cell must name one of:

  CC0
  home-made (also spelled homemade) or Apache-2.0
  MIT, and only when the file is code or a shader

"free for personal use" is never accepted, even if the same cell also says
CC0. Missing asset folders are not an error: the run PASSes with "0 files".
Exit 1 prints one line per offending file.
"""
from __future__ import annotations

import argparse, re, sys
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


def licence_rows(text: str) -> list[tuple[list[str], str]]:
    rows: list[tuple[list[str], str]] = []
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
            rows.append((patterns, cells[-1]))
    return rows


def _specificity(pattern: str) -> tuple[int, int]:
    glob = "*" in pattern or "?" in pattern or pattern.endswith("/")
    return (0 if glob else 1, len(pattern))


def _licence_failure(cell: str, rel: str) -> str | None:
    if _DISALLOWED.search(cell):
        return "free for personal use"
    if _CC0.search(cell) or _HOME_MADE.search(cell) or _APACHE.search(cell):
        return None
    if _MIT.search(cell):
        if Path(rel).suffix.lower() in CODE_OR_SHADER:
            return None
        return "MIT is only allowed for code and shaders"
    shown = " ".join(cell.split())
    return "licence not allowed (%s)" % shown


def _offending(rel: str, rows: list[tuple[list[str], str]]) -> str | None:
    best: tuple[tuple[int, int], str] | None = None
    for patterns, cell in rows:
        for pattern in patterns:
            if not _matches(pattern, rel):
                continue
            rank = _specificity(pattern)
            if best is None or rank > best[0]:
                best = (rank, cell)
    if best is None:
        return "%s: not listed in ASSETS.md" % rel
    reason = _licence_failure(best[1], rel)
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


def evaluate(root: Path) -> tuple[int, list[str]]:
    files = asset_files(root)
    if not files:
        return 0, ["licence-guard PASS (0 files)"]
    assets_md = root / "ASSETS.md"
    rows: list[tuple[list[str], str]] = []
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


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Check asset licences recorded in ASSETS.md")
    parser.add_argument("--root", default=str(ROOT), help="repository root (default: this repo)")
    args = parser.parse_args(argv)
    code, lines = evaluate(Path(args.root).resolve())
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main())
