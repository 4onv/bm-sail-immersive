"""Compare two simulator clips at the same sampled distance and relative frame.

    python tools/compare_replays.py FIRST_BAKE SECOND_BAKE --nm 30 --start 6 --frames 12
"""
import argparse
import json
from pathlib import Path

from replay_brief import METRICS, brief, read_bake, usable


def compare(first, second):
    if first["sample_nm"] != second["sample_nm"]:
        raise ValueError("Selected bakes have different nearest route samples")
    if (first["latitude"], first["longitude"]) != (second["latitude"], second["longitude"]):
        raise ValueError("Selected route samples have different coordinates")
    for key in METRICS:
        if first["units"][key] != second["units"][key]:
            raise ValueError(f"Incompatible units for {key}")
    right = {row["frame"]: row for row in second["timeline"]}
    frames = []
    for left in first["timeline"]:
        other = right.get(left["frame"])
        if other is None:
            continue
        delta = {}
        for key in METRICS:
            a, b = left[key], other[key]
            delta[key] = round(b - a, 3) if usable(a) and usable(b) else None
        frames.append(dict(frame=left["frame"], first_time=left["time"], second_time=other["time"], delta=delta))
    if not frames:
        raise ValueError("The clips share no relative frames")
    metrics = {}
    for key in METRICS:
        available = [row for row in frames if row["delta"][key] is not None]
        peak = max(available, key=lambda row: abs(row["delta"][key]), default=None)
        metrics[key] = {
            "unit": first["units"][key],
            "paired": len(available),
            "missing": len(frames) - len(available),
            "mean_delta": round(sum(row["delta"][key] for row in available) / len(available), 3)
            if available else None,
            "largest_absolute_difference_frame": peak["frame"] if peak else None,
            "delta_at_that_frame": peak["delta"][key] if peak else None,
        }

    def metadata(report):
        return {k: report[k] for k in ("label", "mode", "departure", "sources", "sample_nm", "first", "last")}

    return dict(first=metadata(first), second=metadata(second), metrics=metrics, frames=frames,
                first_unpaired=first["frames"]-len(frames), second_unpaired=second["frames"]-len(frames))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("first", type=Path)
    parser.add_argument("second", type=Path)
    parser.add_argument("--nm", type=float, default=0)
    parser.add_argument("--start", type=int, default=0)
    parser.add_argument("--frames", type=int, default=24)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    try:
        clips = [brief(read_bake(path), args.nm, args.start, args.frames) for path in (args.first, args.second)]
        report = compare(*clips)
        if args.json:
            print(json.dumps(report, indent=2))
            return
        for key in ("first", "second"):
            meta = report[key]
            print(f"{key}: {meta['label']} · {meta['departure']} · {meta['sample_nm']} nm")
        print("Differences are second minus first at matching offsets from each departure.")
        for key, result in report["metrics"].items():
            change = result["mean_delta"]
            print(f"{METRICS[key]}: mean difference {change if change is not None else 'n/a'} "
                  f"{result['unit']} · {result['paired']} paired, {result['missing']} missing")
        print(f"Unpaired frames: {report['first_unpaired']} first, {report['second_unpaired']} second")
    except (ValueError, KeyError, TypeError, OSError) as error:
        parser.exit(1, f"Compare replays: {error}\n")


if __name__ == "__main__":
    main()
