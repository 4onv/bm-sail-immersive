#!/usr/bin/env python3
"""Offline tests for the v2 baker. No socket: fetch_url_once is replaced.

The recorded body in tools/tests/fixtures/open-meteo-recorded-body.json is a
test double shaped like an Open-Meteo JSON object. It is not a live capture
and it is not shipped weather.
"""
from __future__ import annotations

import hashlib, importlib.util, json, subprocess, sys, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIXTURE_PATH = ROOT / "tools" / "tests" / "fixtures" / "open-meteo-recorded-body.json"
FIXTURE = FIXTURE_PATH.read_bytes()
GUARD = ROOT / "tools" / "data_guard.py"
TIMES = ["2026-07-14T00:00", "2026-07-14T01:00"]


def _load():
    spec = importlib.util.spec_from_file_location("bake_weather_v2", ROOT / "tools" / "bake_weather.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


BAKE = _load()


def _explode(url):
    raise AssertionError("live fetch " + url)


def _wave_body():
    return json.dumps({
        "latitude": 46.0,
        "longitude": -1.5,
        "hourly_units": {
            "wave_height": "m",
            "wave_direction": "°",
            "wave_period": "s",
            "swell_wave_height": "m",
            "swell_wave_direction": "°",
            "swell_wave_period": "s",
        },
        "hourly": {
            "time": TIMES,
            "wave_height": [0.6, 0.5],
            "wave_direction": [265, 270],
            "wave_period": [4.5, 4.6],
            "swell_wave_height": [None, None],
            "swell_wave_direction": [None, None],
            "swell_wave_period": [None, None],
        },
    }).encode("utf-8")


def _current_body(model=None, with_units=True):
    doc = {
        "latitude": 46.1,
        "longitude": -1.3,
        "hourly": {
            "time": TIMES,
            "ocean_current_velocity": [1.25, 0.5],
            "ocean_current_direction": [10, 20],
        },
    }
    if with_units:
        doc["hourly_units"] = {
            "ocean_current_velocity": "kn",
            "ocean_current_direction": "°",
        }
    if model:
        doc["model"] = model
    return json.dumps(doc).encode("utf-8")


def _route(url, current=None):
    if "meteofrance_currents" in url:
        return current if current is not None else _current_body()
    if "marine-api.open-meteo.com" in url:
        return _wave_body()
    return FIXTURE


class BakeWeatherTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.workdir = Path(self.tmp.name)
        self.leg = self.workdir / "leg-fixture.json"
        self.leg.write_text(json.dumps({
            "name": "fixture leg",
            "points": [
                {"lon": -1.2, "lat": 46.0, "nm": 0.0},
                {"lon": -1.4, "lat": 46.2, "nm": 10.0},
            ],
        }), encoding="utf-8")
        BAKE.reset_run_state()
        BAKE.fetch_url_once = _explode

    def tearDown(self):
        self.tmp.cleanup()

    def _install(self, current=None, status_current=200):
        seen = []
        bodies = {}

        def fetch(url):
            seen.append(url)
            if "meteofrance_currents" in url and status_current != 200:
                body = b'{"error":true,"reason":"no data"}'
            else:
                body = _route(url, current)
            bodies[url] = body
            return status_current if "meteofrance_currents" in url else 200, body

        BAKE.fetch_url_once = fetch
        return seen, bodies

    def _bake(self, mode, hours=2, points=2, depart="2026-07-14"):
        out = self.workdir / ("weather-%s.json" % mode)
        return BAKE.bake(self.leg, depart, mode, hours, points, out)

    def test_size_budget_refuses_oversize_and_writes_nothing(self):
        path = self.workdir / "big.json"
        with self.assertRaises(SystemExit) as ctx:
            BAKE.write_baked(path, {"pad": "x" * (BAKE.SIZE_BUDGET + 50)})
        message = str(ctx.exception)
        self.assertIn("--hours", message)
        self.assertIn("--points", message)
        self.assertFalse(path.exists())
        BAKE.assert_budget(b"x" * BAKE.SIZE_BUDGET)

    def test_leg_id_and_default_output_path(self):
        with self.assertRaises(SystemExit):
            BAKE.leg_id(Path("notes.json"))
        self.assertEqual(
            BAKE.default_output(Path("data/leg-larochelle-60nm.json"), "forecast", __import__("datetime").date(2026, 12, 20)),
            BAKE.ROOT / "data/baked/leg-larochelle-60nm/weather-forecast-2026-12-20.json",
        )

    def test_gust_floor_still_never_below_wind(self):
        hours = [
            {"wind_speed_10m": 10, "wind_gusts_10m": 4},
            {"wind_speed_10m": 5, "wind_gusts_10m": 8},
        ]
        BAKE.apply_gust_consistency(hours, "reanalysis")
        self.assertEqual(hours[0]["wind_gusts_10m"], 10)
        self.assertEqual(hours[0]["wind_gusts_10m_provider"], 4.0)
        self.assertTrue(hours[0]["gust_floored"])
        self.assertEqual(hours[1]["wind_gusts_10m"], 8)
        self.assertFalse(hours[1]["gust_floored"])
        aligned = [
            {"wind_speed_10m": 5, "wind_gusts_10m": 6},
            {"wind_speed_10m": 5, "wind_gusts_10m": 9},
        ]
        BAKE.apply_gust_consistency(aligned, "forecast")
        self.assertEqual(aligned[0]["wind_gusts_10m"], 9)
        self.assertTrue(aligned[0]["gust_window_aligned"])

    def test_replay_hash_on_recorded_fixture(self):
        digest = hashlib.sha256(FIXTURE).hexdigest()
        doc = {"provenance": {"requests": [{
            "endpoint": "https://archive-api.open-meteo.com/v1/archive",
            "query": "offline-fixture=1",
            "sha256": digest,
        }]}}
        called = []

        def fetch(url):
            called.append(url)
            return 200, FIXTURE

        report = BAKE.replay_document(doc, fetch)
        self.assertEqual(called, ["https://archive-api.open-meteo.com/v1/archive?offline-fixture=1"])
        self.assertTrue(report["results"][0]["match"])
        self.assertEqual(report["results"][0]["actual_sha256"], digest)
        changed = BAKE.replay_document(doc, lambda url: (200, FIXTURE + b"\n"))
        self.assertFalse(changed["results"][0]["match"])
        self.assertNotEqual(changed["results"][0]["actual_sha256"], digest)

    def test_legacy_replay_does_not_call_fetch(self):
        doc = json.loads((ROOT / "data/baked/weather-reanalysis-2026-07-14.json").read_text(encoding="utf-8"))
        report = BAKE.replay_document(doc, _explode)
        self.assertTrue(report["skipped"])
        self.assertEqual(report["reason"], "no provenance.requests")

    def test_cli_replay_legacy_skips_without_editing(self):
        src = ROOT / "data/baked/weather-reanalysis-2026-07-14.json"
        before = src.read_bytes()
        log = self.workdir / "replay-log.txt"
        result = subprocess.run(
            [sys.executable, str(ROOT / "tools/bake_weather.py"), "--replay", str(src), "--log", str(log)],
            cwd=ROOT, capture_output=True, text=True, check=False,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("REPLAY SKIP no provenance.requests", result.stdout)
        self.assertEqual(src.read_bytes(), before)
        self.assertIn("api_calls 0", log.read_text(encoding="utf-8"))

    def test_provenance_shape_hashes_and_data_guard(self):
        seen, bodies = self._install()
        doc, path, size = self._bake("reanalysis")
        self.assertLessEqual(size, BAKE.SIZE_BUDGET)
        self.assertEqual(doc["schema"], "bm-sail-weather/2")
        self.assertEqual(doc["label_fr"], BAKE.LABELS["reanalysis"][0])
        self.assertEqual(doc["label_en"], BAKE.LABELS["reanalysis"][1])
        for key in ("source", "licence", "retrieved_at", "mode", "coverage"):
            self.assertIsInstance(doc[key], str)
            self.assertTrue(doc[key].strip())
        self.assertIn("CC BY 4.0", doc["licence"])
        self.assertIn("10.24381/cds.adbb2d47", doc["licence"])
        self.assertIn("no endorsement", doc["licence"])
        self.assertIn(BAKE.CURRENT_SOURCE, doc["source"])
        hour = doc["samples"][0]["hours"][0]
        self.assertEqual(hour["wind_speed_10m"], 10.0)
        self.assertEqual(hour["wind_gusts_10m_provider"], 3.0)
        self.assertEqual(hour["wind_gusts_10m"], 10.0)
        self.assertIsNone(hour["swell_wave_height"])
        self.assertEqual(hour["ocean_current_velocity"], 1.25)
        self.assertEqual(hour["ocean_current_direction"], 10)
        self.assertEqual(doc["units"]["ocean_current_velocity"], "kn")
        self.assertEqual(doc["units"]["ocean_current_direction"], "deg (towards)")
        self.assertIsNone(doc["provenance"]["models_returned"])
        self.assertEqual(len(doc["provenance"]["baker_git_sha"]), 40)
        requests = doc["provenance"]["requests"]
        self.assertEqual(len(requests), 6)
        self.assertTrue(any("models=era5" in req["query"] and req["models_returned"] is None for req in requests))
        for req in requests:
            self.assertEqual(set(req), set(BAKE.PUBLIC_REQUEST_KEYS))
            self.assertRegex(req["requested_at"], r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")
            self.assertRegex(req["sha256"], r"^[0-9a-f]{64}$")
            self.assertIsInstance(req["http_status"], int)
            url = req["endpoint"] + "?" + req["query"]
            self.assertEqual(req["sha256"], hashlib.sha256(bodies[url]).hexdigest())
        self.assertIn("archive-api.open-meteo.com", seen[0])
        raw = path.read_bytes()
        report = BAKE.replay_path(path, lambda url: (200, bodies[url]))
        self.assertTrue(all(item["match"] for item in report["results"]))
        differ = BAKE.replay_path(path, lambda url: (200, bodies[url] + b"\n"))
        self.assertTrue(any(not item["match"] for item in differ["results"]))
        self.assertEqual(path.read_bytes(), raw)
        checked = subprocess.run(
            [sys.executable, str(GUARD), "--file", str(path)],
            cwd=ROOT, capture_output=True, text=True, check=False,
        )
        self.assertEqual(checked.returncode, 0, checked.stdout + checked.stderr)
        self.assertIn("PASS", checked.stdout)

    def test_current_http_error_stays_null_without_claiming_the_source(self):
        self._install(status_current=400)
        doc, path, _ = self._bake("analysis")
        hour = doc["samples"][0]["hours"][0]
        self.assertIsNone(hour["ocean_current_velocity"])
        self.assertIsNone(hour["ocean_current_direction"])
        self.assertNotIn("SMOC", doc["source"])
        self.assertEqual(doc["attribution"], BAKE.ATTR)
        self.assertEqual(doc["licence"], BAKE.LICENCE)
        bad = [req for req in doc["provenance"]["requests"] if "meteofrance_currents" in req["query"]]
        self.assertEqual([req["http_status"] for req in bad], [400, 400])
        checked = subprocess.run(
            [sys.executable, str(GUARD), "--file", str(path)],
            cwd=ROOT, capture_output=True, text=True, check=False,
        )
        self.assertEqual(checked.returncode, 0, checked.stdout + checked.stderr)

    def test_current_numbers_without_units_abort_before_write(self):
        def fetch(url):
            if "meteofrance_currents" in url:
                return 200, _current_body(with_units=False)
            return 200, _route(url, _current_body())

        BAKE.fetch_url_once = fetch
        out = self.workdir / "weather-reanalysis.json"
        with self.assertRaises(SystemExit) as ctx:
            BAKE.bake(self.leg, "2026-07-14", "reanalysis", 2, 2, out)
        self.assertIn("hourly_units", str(ctx.exception))
        self.assertFalse(out.exists())

    def test_models_returned_come_from_the_body_only(self):
        self._install(current=_current_body(model="meteofrance_currents"))
        doc, _, _ = self._bake("forecast")
        self.assertEqual(doc["provenance"]["models_returned"], ["meteofrance_currents"])
        self.assertTrue(any("models=gfs_seamless" in req["query"] for req in doc["provenance"]["requests"]))
        self.assertNotIn("gfs_seamless", doc["provenance"]["models_returned"])

    def test_mode_endpoints_and_climatology_skips_currents(self):
        cases = (
            ("reanalysis", "archive-api.open-meteo.com", "era5_ocean"),
            ("analysis", "historical-forecast-api.open-meteo.com", "ncep_gfswave025"),
            ("forecast", "api.open-meteo.com", None),
        )
        for mode, host, wave_model in cases:
            seen, _bodies = self._install()
            self._bake(mode)
            winds = [url for url in seen if url.split("/")[2] == host and "wind_speed_10m" in url]
            self.assertTrue(winds, mode)
            waves = [url for url in seen if "marine-api.open-meteo.com" in url and "ocean_current" not in url]
            currents = [url for url in seen if "meteofrance_currents" in url]
            self.assertEqual(len(currents), 2, mode)
            if wave_model:
                self.assertTrue(all("models=%s" % wave_model in url for url in waves), waves)
            else:
                self.assertTrue(all("models=" not in url for url in waves), waves)
        seen, _bodies = self._install()
        doc, _, _ = self._bake("climatology", depart="2027-05-15")
        self.assertEqual(doc["api_calls"], 40)
        self.assertTrue(all("meteofrance_currents" not in url for url in seen))
        self.assertIsNone(doc["samples"][0]["hours"][0]["ocean_current_velocity"])
        self.assertNotIn("SMOC", doc["source"])
        self.assertEqual(doc["label_fr"], BAKE.LABELS["climatology"][0] % BAKE.CLIMO_YEARS)
        self.assertEqual(doc["label_en"], BAKE.LABELS["climatology"][1] % BAKE.CLIMO_YEARS)

    def test_legacy_files_match_15e45eb(self):
        for line in BAKE.legacy_identity_lines():
            self.assertIn("match=yes", line, line)

    def test_offline_report_does_not_fetch(self):
        log = self.workdir / "bake-log.txt"
        code = BAKE.main(["--offline-report", "--log", str(log)])
        self.assertEqual(code, 0)
        text = log.read_text(encoding="utf-8")
        self.assertIn("live_open_meteo_calls 0", text)
        self.assertIn("match=yes", text)
        self.assertNotIn("match=NO", text)
        self.assertIn("api_calls 0", text)
        self.assertIn("size_budget_check PASS", text)


if __name__ == "__main__":
    unittest.main()
