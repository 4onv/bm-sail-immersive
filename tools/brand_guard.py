#!/usr/bin/env python3
"""Fail if a third-party boat-builder or charter brand name appears in the tree or an APK.

PICO Official Rules (content standards): the project must not include third-party
branding. Scan is case-insensitive, whole-word (and compact forms like
"brand46"). Binary files are skipped except an unpacked APK's text members.
"""
from __future__ import annotations

import argparse, base64, os, re, sys, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# Tokens are base64 so this file itself does not contain the names.
BRANDS = [base64.b64decode(x).decode() for x in [
    "TGVvcGFyZA==", "Um9iZXJ0c29u", "Q2FpbmU=", "U3Vuc2FpbA==", "TW9vcmluZ3M=",
    "TGFnb29u", "TmF1dGl0ZWNo", "Rm91bnRhaW5l", "UGFqb3Q=", "T3V0cmVtZXI=",
    "UHJpdmlsZWdl", "UHJpdmlsw6hnZQ==", "Q2F0YW5h", "R3VuYm9hdA==", "U2Vhd2luZA==",
]]
COMPACT = [base64.b64decode(x).decode() for x in [
    "bGVvcGFyZFxzKjQ2", "bGVvcGFyZDQ2", "cm9iZXJ0c29uXHMqKGFuZHwmKVxzKmNhaW5l",
    "aGhccypjYXRhbWFyYW4=", "YmFsaVxzKmNhdGFtYXJhbnM=",
]]

SKIP_DIRS = {".git", ".godot", "__pycache__", ".venv", "node_modules"}
TEXT_EXT = {
    ".md", ".txt", ".py", ".gd", ".shader", ".tscn", ".godot", ".json", ".csv",
    ".yml", ".yaml", ".toml", ".sh", ".xml", ".html", ".css", ".js", ".cfg",
    ".properties", ".gradle", ".kts", ".java", ".kt", ".cs", ".gitignore",
    ".gitattributes", "",
}

def patterns():
    parts = [r"\b" + re.escape(b) + r"\b" for b in BRANDS] + COMPACT
    return re.compile("|".join(parts), re.I)

def iter_files(root: Path):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fn in filenames:
            p = Path(dirpath) / fn
            if p.suffix.lower() in TEXT_EXT or p.name in {"LICENSE", "NOTICE", "README"}:
                yield p

def scan_text(label: str, text: str, pat) -> list[str]:
    hits = []
    for i, line in enumerate(text.splitlines(), 1):
        m = pat.search(line)
        if m:
            hits.append("%s:%d: %s" % (label, i, m.group(0)))
    return hits

def scan_apk(apk: Path, pat) -> list[str]:
    hits = []
    with zipfile.ZipFile(apk) as z:
        for name in z.namelist():
            if name.endswith("/"):
                continue
            # XML, text, assets, META-INF comments; skip compressed binaries
            if name.endswith((".png", ".jpg", ".jpeg", ".webp", ".so", ".dex", ".ogg", ".wav")):
                continue
            try:
                data = z.read(name)
            except Exception:
                continue
            try:
                text = data.decode("utf-8")
            except UnicodeDecodeError:
                text = data.decode("latin-1", "replace")
                # skip if mostly binary
                if text.count("\x00") > 0 or sum(c < " " and c not in "\t\r\n" for c in text[:2000]) > 50:
                    continue
            hits.extend(scan_text("apk:%s" % name, text, pat))
    return hits

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "path",
        nargs="?",
        help="directory to scan, or an .apk file to unpack and scan",
    )
    ap.add_argument("--root", default=str(ROOT))
    ap.add_argument("--apk", help="optional unsigned or signed APK to unpack and scan")
    a = ap.parse_args()
    root = Path(a.root)
    apk = a.apk
    if a.path:
        extra = Path(a.path)
        if extra.is_dir():
            root = extra
        elif extra.is_file() and extra.suffix.lower() == ".apk":
            if not apk:
                apk = str(extra)
        else:
            print("brand-guard FAIL: path is not a directory or an APK: %s" % extra)
            return 1
    pat = patterns()
    hits = []
    for f in iter_files(root):
        try:
            text = f.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        hits.extend(scan_text(str(f.relative_to(root)), text, pat))
    if apk:
        hits.extend(scan_apk(Path(apk), pat))
    if hits:
        print("brand-guard FAIL (%d hit(s)):" % len(hits))
        print("\n".join(hits[:80]))
        return 1
    print("brand-guard PASS (root=%s%s)" % (root, (", apk="+apk if apk else "")))
    return 0

if __name__ == "__main__":
    sys.exit(main())
