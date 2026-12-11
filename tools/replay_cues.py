"""Make a subtitle track for a time-compressed simulator rehearsal."""
import argparse
import math
from html import escape
from pathlib import Path

from replay_brief import METRICS, brief, read_bake


def timestamp(milliseconds):
    hours, remainder = divmod(milliseconds, 3600000)
    minutes, remainder = divmod(remainder, 60000)
    seconds, fraction = divmod(remainder, 1000)
    return f"{hours:02d}:{minutes:02d}:{seconds:02d}.{fraction:03d}"


def subtitles(report, seconds_per_frame, metrics):
    if not math.isfinite(seconds_per_frame) or not 0.1 <= seconds_per_frame <= 3600:
        raise ValueError("Choose 0.1 to 3600 seconds per frame")
    cues = ["WEBVTT", ""]
    for index, row in enumerate(report["timeline"]):
        start = round(index * seconds_per_frame * 1000)
        end = round((index + 1) * seconds_per_frame * 1000)
        values = []
        for key in metrics:
            value = row[key]
            reading = "n/a" if value is None else f"{value} {report['units'][key]}"
            values.append(f"{METRICS[key]} {reading}")
        # Escape cue text separately from the timing directive.
        title = f"{report['label']} · {report['sample_nm']} nm · {row['time']}"
        cues.extend([str(index + 1), f"{timestamp(start)} --> {timestamp(end)}",
                     escape(title), escape(" · ".join(values)), ""])
    return "\n".join(cues) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bake", type=Path)
    parser.add_argument("--nm", type=float, default=0)
    parser.add_argument("--start", type=int, default=0)
    parser.add_argument("--frames", type=int, default=4)
    parser.add_argument("--seconds-per-frame", type=float, default=3)
    parser.add_argument("--metric", action="append", choices=list(METRICS))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.output.resolve() == args.bake.resolve():
            raise ValueError("Choose a distinct subtitle output")
        report = brief(read_bake(args.bake), args.nm, args.start, args.frames)
        metrics = list(dict.fromkeys(args.metric or ["wind_speed_10m", "wave_height"]))
        track = subtitles(report, args.seconds_per_frame, metrics)
        args.output.write_text(track, encoding="utf-8")
    except (ValueError, OSError, KeyError, TypeError) as error:
        parser.exit(1, f"Replay cues: {error}\n")


if __name__ == "__main__":
    main()
