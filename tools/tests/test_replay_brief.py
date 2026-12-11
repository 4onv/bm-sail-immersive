import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from replay_brief import BAKES, brief, html_report, read_bake, sample_at, summary
from replay_windows import find_windows
from compare_replays import compare
from replay_cues import subtitles


class TestReplayBrief(unittest.TestCase):
    def test_each_shipped_mode(self):
        modes = set()
        for path in BAKES.glob("*.json"):
            data = read_bake(path)
            report = brief(data, 31, 2, 3)
            modes.add(report["mode"])
            self.assertEqual(report["frames"], 3)
            self.assertEqual(report["sample_nm"], 30)
            self.assertEqual(report["timeline"][0]["frame"], 2)
            self.assertIn(report["label"], html_report(report))
        self.assertEqual(modes, {"analysis", "forecast", "reanalysis", "climatology"})

    def test_missing_required_value_splits_clip(self):
        hours = [{"h": i, "wave_height": v} for i, v in enumerate([1, 2, None, 2, 1, 1, 3])]
        data = {"samples": [{"nm": 30, "hours": hours}]}
        clips = find_windows(data, {"wave_height": (1, 2)}, 2)
        self.assertEqual([(c["start"], c["frames"]) for c in clips], [(0, 2), (3, 3)])
        self.assertEqual(clips[0]["first"], "Climatology hour 00")

    def test_missing_values_excluded_from_statistics(self):
        hours = [{"h": i, "wave_height": v} for i, v in enumerate([None, 0, 2])]
        stats = summary(hours, "wave_height")
        self.assertEqual(stats["average"], 1)
        self.assertEqual(stats["missing"], 1)
        self.assertEqual(stats["peak"], "Climatology hour 02")
        self.assertIsNone(summary(hours, "wind_speed_10m")["maximum"])

    def test_invalid_selection(self):
        data = read_bake(next(BAKES.glob("*.json")))
        for nm in [float("nan"), -1, 61]:
            with self.assertRaises(ValueError):
                sample_at(data, nm)
        with self.assertRaises(ValueError):
            brief(data, 0, 48, 1)
        with self.assertRaises(ValueError):
            find_windows(data, {"wave_height": (2, 1)}, 1)

    def test_subtitles_use_editor_timing_and_preserve_missing_swell(self):
        data = read_bake(next(BAKES.glob("*climatology*")))
        clip = brief(data, 30, 5, 2)
        track = subtitles(clip, 2.5, ["swell_wave_height"])
        self.assertIn("00:00:02.500 --> 00:00:05.000", track)
        self.assertIn("Climatology hour 05", track)
        self.assertIn("Swell height n/a", track)

    def test_pairing_counts_unmatched_tail_and_zero_difference(self):
        data = read_bake(next(BAKES.glob("*forecast*")))
        first = brief(data, 30, 1, 5)
        second = brief(data, 30, 2, 2)
        result = compare(first, second)
        self.assertEqual(result["first_unpaired"], 3)
        self.assertEqual(result["metrics"]["wind_speed_10m"]["mean_delta"], 0)


if __name__ == "__main__":
    unittest.main()
