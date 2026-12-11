import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from replay_brief import BAKES, brief, html_report, read_bake, sample_at, summary
from replay_windows import find_windows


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


if __name__ == "__main__":
    unittest.main()
