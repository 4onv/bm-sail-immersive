"""Explore baked conditions for a simulator demonstration, without fetching weather."""
import argparse
import json
import math
from html import escape
from pathlib import Path
from statistics import mean

BAKES = Path(__file__).resolve().parents[1] / "data/baked"
METRICS = {"wind_speed_10m": "Wind", "wind_gusts_10m": "Gust",
           "wave_height": "Wave height", "wave_period": "Wave period",
           "swell_wave_height": "Swell height"}
MODES = ("analysis", "climatology", "forecast", "reanalysis")


def read_bake(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") not in ("bm-sail-weather/1", "bm-sail-weather/2") or data.get("mode") not in MODES:
        raise ValueError(f"{path.name}: unsupported weather bake")
    if not data.get("samples"):
        raise ValueError(f"{path.name}: empty route")
    return data


def sample_at(data, nm):
    if not math.isfinite(nm):
        raise ValueError("Route distance must be finite")
    samples = sorted(data["samples"], key=lambda sample: sample["nm"])
    if not samples[0]["nm"] <= nm <= samples[-1]["nm"]:
        raise ValueError(f"Choose a distance between {samples[0]['nm']} and {samples[-1]['nm']} nm")
    return min(samples, key=lambda sample: abs(sample["nm"] - nm))


def label(hour):
    return hour["t"] if "t" in hour else f"Climatology hour {hour['h']:02d}"


def usable(value):
    return type(value) in (int, float) and math.isfinite(value)


def summary(hours, metric):
    readings = [(hour[metric], label(hour)) for hour in hours if usable(hour.get(metric))]
    if not readings:
        return dict(count=0, missing=len(hours), minimum=None, maximum=None, average=None, peak=None)
    values = [v for v, _ in readings]
    maximum = max(values)
    return dict(count=len(values), missing=len(hours)-len(values), minimum=min(values),
                maximum=maximum, average=round(mean(values), 2),
                peak=next(t for v, t in readings if v == maximum))


def brief(data, nm, start, duration):
    sample = sample_at(data, nm)
    if start < 0 or duration < 1 or start >= len(sample["hours"]):
        raise ValueError("Choose an available starting frame and a positive frame count")
    hours = sample["hours"][start:start+duration]
    return dict(mode=data["mode"], label=data["label_en"], departure=data["departure_date_utc"],
                sources=data["sources"], requested_nm=nm, sample_nm=sample["nm"],
                latitude=sample["lat"], longitude=sample["lon"], units=data["units"],
                first=label(hours[0]), last=label(hours[-1]), frames=len(hours),
                metrics={metric: summary(hours, metric) for metric in METRICS},
                timeline=[{"frame": i, "time": label(hour), **{m: hour.get(m) for m in METRICS}}
                          for i, hour in enumerate(hours, start)])


def display(value):
    return "n/a" if value is None else str(value)


def text_report(report):
    lines = [report["label"], f"Departure {report['departure']} · {report['sample_nm']} nm sampled",
             f"{report['first']} to {report['last']} · {report['frames']} frames"]
    for metric, stats in report["metrics"].items():
        lines.append(f"{METRICS[metric]} ({report['units'][metric]}): "
                     f"{display(stats['minimum'])} to {display(stats['maximum'])}, "
                     f"peak {display(stats['peak'])}, {stats['missing']} missing")
    return "\n".join(lines + list(report["sources"]) + ["Simulation only — not for navigation."])


def html_report(report):
    def cell(value):
        return escape(display(value))
    parts = ['<!doctype html><html lang="en"><meta charset="utf-8"><title>Sail replay brief</title>',
             '<style>body{font:1rem system-ui;color:#173643;max-width:65rem;margin:2rem auto;padding:0 1rem}table{border-collapse:collapse}th,td{padding:.45rem;border-bottom:1px solid #ccd;text-align:left}pre{white-space:pre-wrap}summary{cursor:pointer}</style>',
             '<main><h1>Simulator replay brief</h1>', f'<pre>{cell(text_report(report))}</pre>',
             '<details open><summary>Hourly frames</summary><table><thead><tr><th>Frame</th><th>Time</th>']
    for key, name in METRICS.items():
        parts.append(f'<th>{cell(name)} ({cell(report["units"][key])})</th>')
    parts.append('</tr></thead><tbody>')
    for hour in report["timeline"]:
        parts.append('<tr>' + ''.join(f'<td>{cell(hour[key])}</td>' for key in ("frame", "time", *METRICS)) + '</tr>')
    packet = json.dumps(dict(metric_labels=METRICS, timeline=report["timeline"], units=report["units"]))
    view = Path(__file__).with_name("replay_view.html").read_text(encoding="utf-8")
    return "\n".join(parts + ['</tbody></table></details>', view.replace("__REPLAY__", packet.replace("<", "\\u003c")), '</main></html>'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bake", type=Path, nargs="?")
    parser.add_argument("--list", action="store_true", help="List baked modes and available frames")
    parser.add_argument("--nm", type=float, default=0, help="Select the nearest sampled route distance")
    parser.add_argument("--start", type=int, default=0, help="First frame index (zero based)")
    parser.add_argument("--frames", type=int, default=24)
    parser.add_argument("--format", choices=("text", "html", "json"), default="text")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    try:
        if args.list:
            for path in sorted(BAKES.glob("*.json")):
                data = read_bake(path)
                print(path.name, data["label_en"], ", ".join(
                    f"{s['nm']} nm ({len(s['hours'])} frames)" for s in data["samples"]))
            return
        if not args.bake:
            parser.error("Choose a bake or use --list")
        report = brief(read_bake(args.bake), args.nm, args.start, args.frames)
        value = {"text": text_report, "html": html_report,
                 "json": lambda obj: json.dumps(obj, indent=2)}[args.format](report)
        if args.output:
            if args.output.resolve() == args.bake.resolve():
                raise ValueError("Choose an output file different from the input bake")
            args.output.write_text(value, encoding="utf-8")
        else:
            print(value)
    except (KeyError, ValueError, TypeError, OSError) as error:
        parser.exit(1, f"Replay brief: {error}\n")


if __name__ == "__main__":
    main()
