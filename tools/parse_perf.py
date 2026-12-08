#!/usr/bin/env python3
"""Turn bmsail-perf: lines into S4 rows.

Reads logcat or stdout. Keeps lines that contain the prefix. Prints a
Markdown table and, with --json, a JSON object of the same rows.

Numeric gates are the targets written in docs/PLAN.md (success criterion 2
and the S4 table): average fps >= 30, 95th-percentile frame time < 50 ms,
over 2 minutes (120 s). They are targets, not measurements. The full RULES
§9 text is not in this repository. ANR and the crash buffer are n/a: this
log does not record them. No draw-call or triangle target is stated in
docs/PLAN.md, so those budget rows are n/a.

The p95 row is an upper bound: the maximum of the per-window p95_frame_ms
values, when every window has one. The session nearest-rank p95 is at most
that maximum. p95_frame_ms_lt_50 is PASS when the bound is under 50 ms,
FAIL when every window p95 is at least 50 ms, and n/a when the log does
not decide it.

A file whose name contains "synthetic_" is a fixture. The report says so
and is not a measurement.

Missing or non-numeric tokens stay n/a. They are not treated as 0.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

PREFIX = "bmsail-perf:"
FIELDS = (
    "window_s",
    "frames",
    "avg_fps",
    "avg_frame_ms",
    "p95_frame_ms",
    "max_frame_ms",
    "draw_calls",
    "primitives",
    "static_memory_bytes",
    "xr_active",
    "refresh_hz",
)

# docs/PLAN.md success criterion 2 and the S4 row "Average fps / 95p frame time".
AVG_FPS_MIN = 30.0
P95_FRAME_MS_LIMIT = 50.0
DURATION_MIN_S = 120.0

NA = "n/a"


def as_float(token: str | None) -> float | None:
    if token is None or token == "" or token == NA:
        return None
    try:
        value = float(token)
    except ValueError:
        return None
    if not math.isfinite(value):
        return None
    return value


def parse_samples(text: str) -> list[dict[str, str]]:
    samples: list[dict[str, str]] = []
    for line in text.splitlines():
        idx = line.find(PREFIX)
        if idx < 0:
            continue
        payload = line[idx + len(PREFIX) :].strip()
        found: dict[str, str] = {}
        for tok in payload.split():
            if "=" not in tok:
                continue
            key, value = tok.split("=", 1)
            if key == "":
                continue
            found[key] = value if value != "" else NA
        if not found:
            continue
        sample = {key: found.get(key, NA) for key in FIELDS}
        for key, value in found.items():
            if key not in sample:
                sample[key] = value
        samples.append(sample)
    return samples


def _column(samples: list[dict[str, str]], key: str, ok) -> list[float] | None:
    if not samples:
        return None
    values: list[float] = []
    for sample in samples:
        value = as_float(sample.get(key, NA))
        if value is None or not ok(value):
            return None
        values.append(value)
    return values


def _fmt_fixed(value: float | None, digits: int = 3) -> str:
    if value is None:
        return NA
    return f"{value:.{digits}f}"


def _fmt_int(value: float | None) -> str:
    if value is None:
        return NA
    return str(int(value))


def _session_p95(samples: list[dict[str, str]]) -> tuple[float | None, str, str, str]:
    """Upper bound of the session nearest-rank p95, plus the budget decision.

    Each window p95 is a nearest rank, so at least 95% of that window's frames
    are at or under it. The maximum of those values is therefore at or above
    the session nearest-rank p95, when every window has a numeric p95.

    The budget is PASS when that bound is under 50 ms. It is FAIL when every
    window p95 is at least 50 ms: that is a lower bound, so the session p95
    is also at least 50 ms. Any other log is undecidable.
    """
    if not samples:
        note = "no bmsail-perf line"
        return None, note, NA, note
    values: list[float] = []
    for sample in samples:
        one = as_float(sample.get("p95_frame_ms", NA))
        if one is None or one < 0.0:
            note = (
                "upper bound unavailable: at least one window has no numeric "
                "p95_frame_ms, so the maximum is not an upper bound of the session p95"
            )
            return None, note, NA, note + ". p95 < 50 ms is undecidable"
        values.append(one)
    bound = max(values)
    row_note = (
        "upper bound: maximum of the per-window p95_frame_ms values. "
        "The session nearest-rank p95 is at most this value"
    )
    if bound < P95_FRAME_MS_LIMIT:
        decision_note = (
            row_note
            + ". The bound is under 50 ms, so the session p95 is under 50 ms"
        )
        return bound, row_note, "PASS", decision_note
    if min(values) >= P95_FRAME_MS_LIMIT:
        decision_note = (
            "every per-window p95_frame_ms is at least 50 ms, so the session "
            "nearest-rank p95 is at least 50 ms. The reported figure is still an "
            "upper bound (the maximum of those window values)"
        )
        return bound, row_note, "FAIL", decision_note
    decision_note = (
        row_note
        + ". The bound is not under 50 ms, and at least one window p95 is under "
        "50 ms, so p95 < 50 ms is undecidable"
    )
    return bound, row_note, NA, decision_note


def summarize(samples: list[dict[str, str]]) -> dict[str, str | None]:
    windows = _column(samples, "window_s", lambda v: v > 0.0)
    frames = _column(samples, "frames", lambda v: v >= 0.0 and v == math.trunc(v))
    maxima = _column(samples, "max_frame_ms", lambda v: v >= 0.0)
    draws = _column(samples, "draw_calls", lambda v: v >= 0.0 and v == math.trunc(v))
    prims = _column(samples, "primitives", lambda v: v >= 0.0 and v == math.trunc(v))
    duration = sum(windows) if windows is not None else None
    frame_count = sum(frames) if frames is not None else None
    avg_fps = None
    if duration is not None and frame_count is not None and duration > 0.0:
        avg_fps = frame_count / duration
    p95, p95_note, p95_budget, p95_budget_note = _session_p95(samples)
    max_ms = max(maxima) if maxima is not None else None
    draw_calls = max(draws) if draws is not None else None
    primitives = max(prims) if prims is not None else None
    return {
        "avg_fps": avg_fps,
        "p95_frame_ms": p95,
        "p95_note": p95_note,
        "p95_budget": p95_budget,
        "p95_budget_note": p95_budget_note,
        "max_frame_ms": max_ms,
        "draw_calls": draw_calls,
        "primitives": primitives,
        "duration_s": duration,
        "frames": frame_count,
    }


def _budget_row(check: str, result: str, notes: str) -> dict[str, str]:
    return {"check": check, "result": result, "notes": notes}


def budget(summary: dict) -> list[dict[str, str]]:
    """PASS/FAIL only where the parsed log and docs/PLAN.md decide it."""
    plan = (
        "docs/PLAN.md success criterion 2 and the S4 table; "
        "not a measured figure. Full RULES §9 is not in this repository."
    )
    avg = summary["avg_fps"]
    if avg is None:
        avg_result = NA
    elif avg < AVG_FPS_MIN:
        avg_result = "FAIL"
    else:
        avg_result = "PASS"
    p95_result = summary["p95_budget"]
    duration = summary["duration_s"]
    if duration is None:
        dur_result = NA
    elif duration >= DURATION_MIN_S:
        dur_result = "PASS"
    else:
        dur_result = "FAIL"
    return [
        _budget_row("avg_fps_ge_30", avg_result, plan),
        _budget_row("p95_frame_ms_lt_50", p95_result, summary["p95_budget_note"] + ". " + plan),
        _budget_row(
            "duration_covers_2min",
            dur_result,
            "2 minutes is 120 s in docs/PLAN.md success criterion 2. " + plan,
        ),
        _budget_row(
            "draw_calls",
            NA,
            "docs/PLAN.md states no draw-call target. " + plan,
        ),
        _budget_row(
            "triangles",
            NA,
            "docs/PLAN.md states no triangle target. The log counter is primitives "
            "(points, lines, or triangles), not a triangle count. " + plan,
        ),
        _budget_row(
            "max_frame_ms",
            NA,
            "docs/PLAN.md states no max-frame-time target. " + plan,
        ),
        _budget_row(
            "anr",
            NA,
            "A bmsail-perf line does not record ANR. " + plan,
        ),
        _budget_row(
            "crash_buffer",
            NA,
            "A bmsail-perf line does not record `adb logcat -b crash`. " + plan,
        ),
    ]


def build(text: str, source_name: str) -> dict:
    samples = parse_samples(text)
    summary = summarize(samples)
    synthetic = "synthetic_" in Path(source_name).name
    prim_note = NA if summary["primitives"] is None else _fmt_int(summary["primitives"])
    rows = [
        {
            "metric": "avg_fps",
            "result": _fmt_fixed(summary["avg_fps"]),
            "notes": "sum of frames divided by sum of window_s; the per-line avg_fps token is not reused",
        },
        {
            "metric": "p95_frame_ms",
            "result": _fmt_fixed(summary["p95_frame_ms"]),
            "notes": summary["p95_note"],
        },
        {
            "metric": "max_frame_ms",
            "result": _fmt_fixed(summary["max_frame_ms"]),
            "notes": "maximum of per-window max_frame_ms; n/a if any window is missing it",
        },
        {
            "metric": "draw_calls",
            "result": _fmt_int(summary["draw_calls"]),
            "notes": "maximum of per-window snapshots; n/a if any window is n/a",
        },
        {
            "metric": "triangles",
            "result": NA,
            "notes": "primitives counter is points, lines, or triangles. primitives=" + prim_note,
        },
        {
            "metric": "duration_s",
            "result": _fmt_fixed(summary["duration_s"]),
            "notes": "sum of window_s; n/a if any window is missing or not positive",
        },
    ]
    return {
        "synthetic": synthetic,
        "source": source_name,
        "sample_count": len(samples),
        "rows": rows,
        "samples": samples,
        "budget": budget(summary),
    }


def render_markdown(payload: dict, with_budget: bool) -> str:
    lines: list[str] = []
    if payload["synthetic"]:
        lines.append("Synthetic fixture. Not a measurement.")
        lines.append("")
    lines.append("| Metric | Result | Notes |")
    lines.append("| --- | --- | --- |")
    labels = {
        "avg_fps": "Average fps",
        "p95_frame_ms": "95p frame time upper bound (ms)",
        "max_frame_ms": "Max frame time (ms)",
        "draw_calls": "Draw calls",
        "triangles": "Triangles",
        "duration_s": "Duration covered (s)",
    }
    for row in payload["rows"]:
        lines.append("| %s | %s | %s |" % (labels[row["metric"]], row["result"], row["notes"]))
    if with_budget:
        lines.append("")
        lines.append(
            "Budget rows use docs/PLAN.md success criterion 2 and the S4 table. "
            "ANR and the crash buffer are n/a. This is not an emulator measurement."
        )
        lines.append("")
        lines.append("| Check | Result | Notes |")
        lines.append("| --- | --- | --- |")
        for row in payload["budget"]:
            lines.append("| %s | %s | %s |" % (row["check"], row["result"], row["notes"]))
    lines.append("")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Parse bmsail-perf lines into S4 rows.")
    parser.add_argument("log", type=Path, help="logcat or stdout text")
    parser.add_argument("--budget", action="store_true", help="print PASS/FAIL rows from docs/PLAN.md")
    parser.add_argument("--json", type=Path, help="write the JSON object to this path")
    args = parser.parse_args(argv)
    if not args.log.is_file():
        print("parse_perf FAIL: cannot read %s" % args.log, file=sys.stderr)
        return 2
    text = args.log.read_text(encoding="utf-8", errors="replace")
    payload = build(text, args.log.name)
    sys.stdout.write(render_markdown(payload, args.budget))
    if args.json is not None:
        args.json.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
