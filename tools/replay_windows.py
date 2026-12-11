"""Find a reproducible clip in the baked simulation by a range of wind and wave values.

Examples, from the repository root:
    python tools/replay_windows.py data/baked/weather-forecast-2026-12-10.json --min-wind 10 --hours 3
    python tools/replay_windows.py data/baked/weather-climatology-2027-05-15.json --max-wave 2 --format json
"""
import argparse
import json
import math
from pathlib import Path

from replay_brief import METRICS, label, read_bake, usable


def matches(hour, bounds):
    for metric, (low, high) in bounds.items():
        value = hour.get(metric)
        if not usable(value):
            return False
        if low is not None and value < low:
            return False
        if high is not None and value > high:
            return False
    return True


def windows(sample, bounds, minimum):
    """Emit maximal adjacent runs. A missing required value splits a run."""
    start = None
    hours = sample["hours"]
    for index in range(len(hours) + 1):
        if index < len(hours) and matches(hours[index], bounds):
            if start is None:
                start = index
            continue
        if start is not None and index - start >= minimum:
            clip = hours[start:index]
            yield dict(nm=sample["nm"], start=start, frames=len(clip),
                       first=label(clip[0]), last=label(clip[-1]),
                       ranges={m: [min(h[m] for h in clip), max(h[m] for h in clip)] for m in bounds})
        start = None


def find_windows(data, bounds, minimum):
    if minimum <= 0:
        raise ValueError("Minimum frame count must be positive")
    if not bounds:
        raise ValueError("Specify at least one wind, gust or wave bound")
    for metric, (low, high) in bounds.items():
        if metric not in METRICS:
            raise ValueError(f"Unknown metric {metric}")
        if any(v is not None and (not math.isfinite(v) or v < 0) for v in (low, high)):
            raise ValueError("Bounds must be finite and nonnegative")
        if low is not None and high is not None and low > high:
            raise ValueError(f"Minimum exceeds maximum for {METRICS[metric]}")
    return [w for sample in data["samples"] for w in windows(sample, bounds, minimum)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bake", type=Path)
    parser.add_argument("--hours", type=int, default=1, help="Minimum consecutive hourly frames")
    parser.add_argument("--format", choices=["text", "json"], default="text")
    options = dict(wind="wind_speed_10m", gust="wind_gusts_10m", wave="wave_height")
    for name in options:
        unit = "m" if name == "wave" else "kn"
        parser.add_argument(f"--min-{name}", type=float, help=f"Inclusive lower limit in {unit}")
        parser.add_argument(f"--max-{name}", type=float, help=f"Inclusive upper limit in {unit}")
    args = parser.parse_args()
    try:
        data = read_bake(args.bake)
        bounds = {}
        for name, metric in options.items():
            pair = getattr(args, "min_" + name), getattr(args, "max_" + name)
            if pair != (None, None):
                bounds[metric] = pair
        clips = find_windows(data, bounds, args.hours)
        if args.format == "json":
            print(json.dumps(dict(mode=data["mode"], label=data["label_en"], departure=data["departure_date_utc"],
                                  sources=data["sources"], units=data["units"], bounds=bounds, clips=clips), indent=2))
        else:
            print(data["label_en"], "· Simulation only")
            print(f"{len(clips)} matching clips")
            for clip in clips:
                print(f"{clip['nm']} nm · {clip['first']} to {clip['last']}"
                      f" · replay_brief.py options: --nm {clip['nm']} --start {clip['start']} --frames {clip['frames']}")
    except (ValueError, OSError, KeyError, TypeError) as error:
        parser.exit(1, f"Replay windows: {error}\n")


if __name__ == "__main__":
    main()
