#!/usr/bin/env python3
"""Bake REAL wind and sea along a leg for a chosen departure date (past or future).

No API key, no account, stdlib only. Never invents a value: a variable the
provider does not return stays null and the app shows "n/a".

Schema bm-sail-weather/2 writes data/baked/<leg-id>/weather-<mode>-<YYYY-MM-DD>.json
with a provenance.requests list (endpoint, query, UTC time, HTTP status, SHA-256
of the raw body), model names only when the response body contains them, and the
baker git SHA. The five data_guard keys stay at the top level.

Running --depart or --replay contacts Open-Meteo. This repository does not do
that while Open-Meteo's commercial-use answer is pending: use --offline-report
(no socket). A live re-bake and a live replay are PICO-30b.

Modes (chosen from the date unless --mode is given), see docs/DATA_SOURCES.md:
  reanalysis   departure >= 7 days ago        ERA5 wind + ERA5-Ocean waves
  analysis     last 7 days                    GFS archived runs (Historical Forecast API)
  forecast     today .. today+15 days         GFS wind + GFS-Wave (+ best-match waves)
  climatology  beyond +15 days                median of the same dates, 10 past years (ERA5);
                                              labelled "climatologie", NOT a forecast
Data via Open-Meteo (CC BY 4.0, free non-commercial API). Attribution is
written into every output file and must stay visible in the scene.
"""
import argparse, datetime as dt, hashlib, json, math, pathlib, statistics, subprocess, sys, time, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
UA = "bm-sail-immersive-spike/0.0 (Association Berry-Mappemonde; contact via GitHub)"
URL_ARCHIVE = "https://archive-api.open-meteo.com/v1/archive"
URL_HISTFC = "https://historical-forecast-api.open-meteo.com/v1/forecast"
URL_FC = "https://api.open-meteo.com/v1/forecast"
URL_MARINE = "https://marine-api.open-meteo.com/v1/marine"
WIND_VARS = "wind_speed_10m,wind_direction_10m,wind_gusts_10m"
WAVE_VARS = "wave_height,wave_direction,wave_period,swell_wave_height,swell_wave_direction,swell_wave_period"
CURRENT_VARS = "ocean_current_velocity,ocean_current_direction"
CURRENT_NAMES = tuple(CURRENT_VARS.split(","))
CURRENT_MODEL = "meteofrance_currents"
SCHEMA = "bm-sail-weather/2"
# 256 KB, planner decision for PICO-30. Checked on the compact JSON bytes.
SIZE_BUDGET = 256 * 1024
ATTR = ("Weather data by Open-Meteo.com (CC BY 4.0). ERA5: Copernicus Climate Change Service / ECMWF "
        "(doi:10.24381/cds.adbb2d47). Waves: ERA5-Ocean (C3S), GFS-Wave (NOAA NCEP), MFWAM "
        "(Meteo-France, generated using E.U. Copernicus Marine Service Information). GFS: NOAA NCEP.")
CURRENT_CREDIT = (" Ocean currents, when present: Meteo-France SMOC via the Open-Meteo Marine API "
                  "(model meteofrance_currents), generated using E.U. Copernicus Marine Service Information.")
CURRENT_SOURCE = "MeteoFrance SMOC currents (Open-Meteo Marine API, model meteofrance_currents)"
# Licence label copied from ATTR, plus the NOAA non-endorsement line required on every bake.
LICENCE = ATTR + " NOAA GFS — no endorsement by NOAA implied."
# Units proven by this baker. Do not add a key whose unit this file does not establish.
# - wind_speed_unit=kn covers wind_speed_10m, wind_gusts_10m and wind_gusts_10m_provider.
# - direction / wave_height / period are the categories already written below; swell_* fields
#   come from the same marine request, which has no separate unit parameter.
# - lat, lon and grid_cells.{wind,wave,current} are decimal degrees (leg GeoJSON coordinates, and the
#   Open-Meteo latitude/longitude of the grid cell).
# - nm is the along-track nautical mile taken from the leg.
# - ocean current units are NOT listed here: they are copied from hourly_units only when that
#   response actually includes the variable (see apply_current_units).
# - http_status is the HTTP status code stored on provenance.requests, not a measurement.
UNITS = {
    "wind": "kn",
    "wave_height": "m",
    "period": "s",
    "direction": "deg (from)",
    "wind_speed_10m": "kn",
    "wind_gusts_10m": "kn",
    "wind_gusts_10m_provider": "kn",
    "wind_direction_10m": "deg (from)",
    "wave_direction": "deg (from)",
    "wave_period": "s",
    "swell_wave_height": "m",
    "swell_wave_direction": "deg (from)",
    "swell_wave_period": "s",
    "lat": "deg",
    "lon": "deg",
    "nm": "nm",
    "grid_cells.wind": "deg",
    "grid_cells.wave": "deg",
    "grid_cells.current": "deg",
    "http_status": "http status code",
}
ERA5_LAG_DAYS = 7
FC_MAX_DAYS = 15
CLIMO_YEARS = 10
PUBLIC_REQUEST_KEYS = ("endpoint", "query", "requested_at", "http_status", "sha256", "models_returned")
LEGACY_FILES = (
    "data/baked/weather-analysis-2026-12-03.json",
    "data/baked/weather-climatology-2027-05-15.json",
    "data/baked/weather-forecast-2026-12-10.json",
    "data/baked/weather-reanalysis-2026-07-14.json",
    "godot/data/weather-analysis-2026-12-03.json",
    "godot/data/weather-climatology-2027-05-15.json",
    "godot/data/weather-forecast-2026-12-10.json",
    "godot/data/weather-reanalysis-2026-07-14.json",
)
LEGACY_GIT = "15e45eb"
CALLS = 0
REQUESTS = []


class ProviderError(Exception):
    """HTTP status other than 200. The body was recorded before this was raised."""


def reset_run_state():
    global CALLS, REQUESTS
    CALLS = 0
    REQUESTS = []


def utc_stamp():
    return dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def is_num(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def encode_query(params):
    items = [(str(key), str(value)) for key, value in params.items()]
    return urllib.parse.urlencode(sorted(items))


def fetch_url_once(url):
    """One HTTP GET. Returns (status, raw body). Connection errors propagate as OSError."""
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            return int(response.status), response.read()
    except urllib.error.HTTPError as exc:
        return int(exc.code), exc.read()


def extract_models(payload):
    """Model names present on the response object. The request query is not a source."""
    found = []
    if not isinstance(payload, dict):
        return found
    for key in ("model", "models"):
        value = payload.get(key)
        if isinstance(value, str) and value.strip():
            found.append(value.strip())
        elif isinstance(value, list):
            for item in value:
                if isinstance(item, str) and item.strip():
                    found.append(item.strip())
    return found


def get(url, params):
    """GET a JSON object. Records every completed HTTP response, including retries."""
    global CALLS
    query = encode_query(params)
    full = url + "?" + query
    for attempt in range(4):
        requested_at = utc_stamp()
        started = time.perf_counter()
        try:
            status, body = fetch_url_once(full)
        except OSError:
            if attempt == 3:
                raise SystemExit("network failure: " + url)
            time.sleep(2 ** attempt * 2)
            continue
        entry = {
            "endpoint": url,
            "query": query,
            "requested_at": requested_at,
            "http_status": status,
            "sha256": hashlib.sha256(body).hexdigest(),
            "models_returned": None,
            "duration_s": time.perf_counter() - started,
        }
        REQUESTS.append(entry)
        CALLS += 1
        if status == 429 or status >= 500:
            if attempt < 3:
                time.sleep(2 ** attempt * 3)
                continue
        if status != 200:
            raise ProviderError("HTTP %s" % status)
        try:
            payload = json.loads(body.decode("utf-8"))
        except (UnicodeError, json.JSONDecodeError):
            raise SystemExit("response was not JSON: " + url)
        if not isinstance(payload, dict):
            raise SystemExit("response JSON was not an object: " + url)
        models = extract_models(payload)
        entry["models_returned"] = models or None
        return payload
    raise SystemExit("network failure: " + url)


def get_optional(url, params):
    """Like get, but a non-200 leaves the recorded request and returns None."""
    try:
        return get(url, params)
    except ProviderError:
        return None


def public_requests():
    return [{key: req[key] for key in PUBLIC_REQUEST_KEYS} for req in REQUESTS]


def aggregate_models(requests):
    seen = []
    for req in requests:
        for name in req.get("models_returned") or []:
            if name not in seen:
                seen.append(name)
    return seen or None


def git_sha():
    try:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "rev-parse", "HEAD"],
            stderr=subprocess.DEVNULL, text=True, timeout=5,
        ).strip()
    except (subprocess.CalledProcessError, OSError):
        return None
    if len(out) == 40 and all(c in "0123456789abcdef" for c in out):
        return out
    return None


def leg_id(path):
    name = pathlib.Path(path).name
    if not (name.startswith("leg-") and name.endswith(".json") and name != "leg-.json"):
        raise SystemExit("--leg must be a data/leg-*.json file, got %s" % name)
    return pathlib.Path(path).stem


def default_output(leg_path, mode, depart):
    return ROOT / "data" / "baked" / leg_id(leg_path) / ("weather-%s-%s.json" % (mode, depart.isoformat()))


def load_leg(path):
    leg_id(path)
    doc = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
    points = doc.get("points") if isinstance(doc, dict) else None
    if not isinstance(points, list) or len(points) < 2:
        raise SystemExit("leg file needs a points array of at least 2 positions")
    return doc


def sample_points(leg, n):
    if n < 1:
        raise SystemExit("--points must be >= 1")
    pts = leg["points"]
    if n == 1:
        first = pts[0]
        return [{"nm": first["nm"], "lat": round(first["lat"], 4), "lon": round(first["lon"], 4)}]
    total = pts[-1]["nm"]
    out = []
    for k in range(n):
        target = total * k / (n - 1)
        for a, b in zip(pts, pts[1:]):
            if a["nm"] <= target <= b["nm"]:
                t = 0 if b["nm"] == a["nm"] else (target - a["nm"]) / (b["nm"] - a["nm"])
                out.append({"nm": round(target, 1), "lat": round(a["lat"] + t * (b["lat"] - a["lat"]), 4),
                            "lon": round(a["lon"] + t * (b["lon"] - a["lon"]), 4)})
                break
    return out


def rows(payload, names):
    h = payload.get("hourly") or {}
    if not isinstance(h, dict):
        return {}
    times = h.get("time") or []
    out = {}
    for i, stamp in enumerate(times):
        rec = {}
        for name in names:
            series = h.get(name)
            if not isinstance(series, list) or i >= len(series):
                rec[name] = None
            else:
                rec[name] = series[i]
        out[stamp] = rec
    return out


def base_params(lat, lon, start, end):
    return {"latitude": lat, "longitude": lon, "start_date": start, "end_date": end,
            "wind_speed_unit": "kn", "timezone": "UTC"}


def wind_marine(lat, lon, start, end, mode):
    base = base_params(lat, lon, start, end)
    if mode == "reanalysis":
        w = get(URL_ARCHIVE, dict(base, hourly=WIND_VARS, models="era5"))
        m = get(URL_MARINE, dict(base, hourly=WAVE_VARS, models="era5_ocean"))
        src = ["ERA5 (Open-Meteo Historical Weather API)", "ERA5-Ocean waves (Open-Meteo Marine API)"]
    elif mode == "analysis":
        w = get(URL_HISTFC, dict(base, hourly=WIND_VARS, models="gfs_seamless"))
        m = get(URL_MARINE, dict(base, hourly=WAVE_VARS, models="ncep_gfswave025"))
        src = ["GFS archived runs (Open-Meteo Historical Forecast API)", "GFS-Wave archived (Open-Meteo Marine API)"]
    else:  # forecast
        w = get(URL_FC, dict(base, hourly=WIND_VARS, models="gfs_seamless"))
        m = get(URL_MARINE, dict(base, hourly=WAVE_VARS))  # best match; horizon may be < 16 d -> nulls stay null
        src = ["GFS forecast (Open-Meteo Forecast API)", "Best-match wave forecast (Open-Meteo Marine API)"]
    return (rows(w, WIND_VARS.split(",")), rows(m, WAVE_VARS.split(",")), src,
            (w.get("latitude"), w.get("longitude")), (m.get("latitude"), m.get("longitude")))


def fetch_currents(lat, lon, start, end):
    """Separate marine call. A non-200 is recorded and treated as not returned."""
    params = dict(base_params(lat, lon, start, end), hourly=CURRENT_VARS, models=CURRENT_MODEL)
    return get_optional(URL_MARINE, params)


def apply_current_units(units, payload):
    """Copy hourly_units for a variable the body actually contains. Never convert."""
    hourly = payload.get("hourly") if isinstance(payload.get("hourly"), dict) else {}
    provided = payload.get("hourly_units") if isinstance(payload.get("hourly_units"), dict) else {}
    for name in CURRENT_NAMES:
        if name not in hourly:
            continue
        series = hourly.get(name) or []
        has_number = any(is_num(value) for value in series)
        raw = provided.get(name)
        unit = raw.strip() if isinstance(raw, str) else ""
        if not unit:
            if has_number:
                raise SystemExit(
                    "Open-Meteo returned %s without hourly_units; refusing to guess a unit" % name
                )
            continue
        if name == "ocean_current_direction" and unit in ("°", "deg", "degree", "degrees"):
            # Marine API docs: direction follows the flow (towards), unlike waves (from).
            units[name] = "deg (towards)"
        else:
            units[name] = unit


def current_grid(payload):
    if not isinstance(payload, dict):
        return None
    lat, lon = payload.get("latitude"), payload.get("longitude")
    if is_num(lat) and is_num(lon):
        return (lat, lon)
    return None


def current_at(series, stamp):
    row = series.get(stamp) if series else None
    if not isinstance(row, dict):
        return {name: None for name in CURRENT_NAMES}
    return {name: row.get(name) for name in CURRENT_NAMES}


def circ_mean(degs):
    s = sum(math.sin(math.radians(d)) for d in degs); c = sum(math.cos(math.radians(d)) for d in degs)
    return None if (s == 0 and c == 0) else round((math.degrees(math.atan2(s, c)) + 360) % 360, 1)


def climatology(lat, lon, depart, hours):
    """Median/circular-mean per hour-of-window over the last CLIMO_YEARS full years (ERA5 + ERA5-Ocean).

    Ocean current is not part of that ERA5 median. The Marine docs list SMOC currents
    as their own data set, so climatology hours keep current values null and this
    function does not request them.
    """
    wind, wave = {}, {}
    last_year = dt.date.today().year - 1
    for y in range(last_year - CLIMO_YEARS + 1, last_year + 1):
        d0 = depart.replace(year=y) if not (depart.month == 2 and depart.day == 29) else dt.date(y, 2, 28)
        d1 = d0 + dt.timedelta(days=(hours // 24) + 1)
        base = base_params(lat, lon, d0.isoformat(), d1.isoformat())
        w = rows(get(URL_ARCHIVE, dict(base, hourly=WIND_VARS, models="era5")), WIND_VARS.split(","))
        m = rows(get(URL_MARINE, dict(base, hourly=WAVE_VARS, models="era5_ocean")), WAVE_VARS.split(","))
        for i, t in enumerate(sorted(w)[:hours]):
            wind.setdefault(i, []).append(w[t])
        for i, t in enumerate(sorted(m)[:hours]):
            wave.setdefault(i, []).append(m[t])
    def agg(samples, names, dirs):
        out = {}
        for n in names:
            vals = [s[n] for s in samples if s.get(n) is not None]
            if not vals: out[n] = None
            elif n in dirs: out[n] = circ_mean(vals)
            else: out[n] = round(statistics.median(vals), 2)
        return out
    wn, vn = WIND_VARS.split(","), WAVE_VARS.split(",")
    return ({i: agg(v, wn, {"wind_direction_10m"}) for i, v in wind.items()},
            {i: agg(v, vn, {"wave_direction", "swell_wave_direction"}) for i, v in wave.items()})


# Open-Meteo docs, read 2026-12-06 (America/Toronto):
# Forecast / GFS API: wind_speed_10m is Instant; wind_gusts_10m is
# "Preceding hour max" (https://open-meteo.com/en/docs and /en/docs/gfs-api).
# Historical Weather API (ERA5): wind_gusts_10m is "Instant" of the indicated
# hour (https://open-meteo.com/en/docs/historical-weather-api).
# The same unit is applied to both fields (verified kn, km/h and m/s). This is
# not a unit bug. Instant wind at T can exceed the preceding-hour gust ending
# at T when the wind is rising; ERA5 can also return a lower instant gust.
# Displayed gust is a consistency floor: max(provider gust, and for
# preceding-hour-max modes the next hour's gust, and the instant wind).
# Raw provider values are kept in wind_gusts_10m_provider. We never invent a
# gust when the provider left it null and there is no window value.

GUST_PRECEDING_HOUR_MODES = ("forecast", "analysis")


def _num(v):
    return None if v is None else float(v)


def apply_gust_consistency(hours, mode):
    """Mutate hours: add provider field and a gust that is never below wind."""
    align_next = mode in GUST_PRECEDING_HOUR_MODES
    raws = [_num(h.get("wind_gusts_10m")) for h in hours]
    for i, h in enumerate(hours):
        speed = _num(h.get("wind_speed_10m"))
        raw = raws[i]
        h["wind_gusts_10m_provider"] = raw
        window = raw
        aligned = False
        if align_next and i + 1 < len(raws) and raws[i + 1] is not None:
            if window is None or raws[i + 1] > window:
                window = raws[i + 1]
                aligned = raw is None or raws[i + 1] > raw
        used = window
        floored = False
        if used is not None and speed is not None and used < speed:
            used = speed
            floored = True
            aligned = False
        h["wind_gusts_10m"] = None if used is None else round(used, 2)
        h["gust_floored"] = floored
        h["gust_window_aligned"] = aligned
    return hours


def attach_currents(hours):
    for hour in hours:
        for name in CURRENT_NAMES:
            hour.setdefault(name, None)
    return hours


def coverage_weather(samples, departure_iso):
    """Leg extent and first/last sample time already present on `samples`. No invented bound."""
    if not samples:
        return "n/a"
    nms = [s["nm"] for s in samples if isinstance(s, dict) and "nm" in s]
    if not nms:
        return "n/a"
    nm_part = "nm %s..%s" % (json.dumps(nms[0]), json.dumps(nms[-1]))
    hours = samples[0].get("hours") if isinstance(samples[0], dict) else None
    if not hours:
        return nm_part
    first, last = hours[0], hours[-1]
    if isinstance(first, dict) and isinstance(last, dict) and "t" in first and "t" in last:
        return "%s; time %s..%s" % (nm_part, first["t"], last["t"])
    if isinstance(first, dict) and isinstance(last, dict) and "h" in first and "h" in last:
        return "%s; hour-index %s..%s (departure %s)" % (
            nm_part, json.dumps(first["h"]), json.dumps(last["h"]), departure_iso)
    return nm_part


def pick_mode(depart, today):
    delta = (depart - today).days
    if delta > FC_MAX_DAYS: return "climatology"
    if delta >= 0: return "forecast"
    return "analysis" if -delta < ERA5_LAG_DAYS else "reanalysis"

LABELS = {
    "reanalysis": ("Rejeu du passé · réanalyse ERA5 (vent) + ERA5-Ocean (vagues)", "Past replay · ERA5 reanalysis (wind) + ERA5-Ocean (waves)"),
    "analysis": ("Rejeu récent · runs GFS archivés", "Recent replay · archived GFS runs"),
    "forecast": ("Prévision GFS (≤ 16 j) · vagues : meilleur modèle", "GFS forecast (≤ 16 d) · waves: best-match model"),
    "climatology": ("CLIMATOLOGIE (médiane ERA5, %d ans) · PAS une prévision", "CLIMATOLOGY (ERA5 median, %d years) · NOT a forecast"),
}


def any_current_number(samples):
    for sample in samples:
        for hour in sample["hours"]:
            for name in CURRENT_NAMES:
                if is_num(hour.get(name)):
                    return True
    return False


def dumps_baked(doc):
    return json.dumps(doc, separators=(",", ":")).encode("utf-8")


def assert_budget(payload):
    if len(payload) > SIZE_BUDGET:
        raise SystemExit(
            "baked file would be %d bytes, over the %d byte (256 KB) budget; lower --hours or --points"
            % (len(payload), SIZE_BUDGET)
        )


def write_baked(path, doc):
    payload = dumps_baked(doc)
    assert_budget(payload)
    path = pathlib.Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)
    return len(payload)


def bake(leg_path, depart, mode, hours, points, out_path, today=None):
    """Build one schema-v2 file. Uses fetch_url_once unless a test replaced it."""
    if hours < 1 or points < 1:
        raise SystemExit("--hours and --points must be >= 1")
    reset_run_state()
    depart = depart if isinstance(depart, dt.date) else dt.date.fromisoformat(depart)
    today = today or dt.datetime.now(dt.timezone.utc).date()
    mode = mode or pick_mode(depart, today)
    if mode not in LABELS:
        raise SystemExit("unknown mode %s" % mode)
    leg_path = pathlib.Path(leg_path)
    leg = load_leg(leg_path)
    pts = sample_points(leg, points)
    end = depart + dt.timedelta(days=(hours // 24))
    samples, sources = [], []
    units = dict(UNITS)
    for p in pts:
        if mode == "climatology":
            wi, mi = climatology(p["lat"], p["lon"], depart, hours)
            hrs = [dict(h=i, **wi.get(i, {}), **mi.get(i, {})) for i in range(hours)]
            attach_currents(hrs)
            sources = ["ERA5 (Open-Meteo Historical Weather API)", "ERA5-Ocean waves (Open-Meteo Marine API)"]
            grid = {"wind": None, "wave": None, "current": None}
        else:
            w, m, sources, gw, gm = wind_marine(p["lat"], p["lon"], depart.isoformat(), end.isoformat(), mode)
            current_payload = fetch_currents(p["lat"], p["lon"], depart.isoformat(), end.isoformat())
            current_rows = rows(current_payload, list(CURRENT_NAMES)) if current_payload else {}
            if current_payload:
                apply_current_units(units, current_payload)
            ts = sorted(w)[:hours]
            empty_wave = {n: None for n in WAVE_VARS.split(",")}
            hrs = []
            for t in ts:
                hour = dict(t=t + "Z", **w[t], **m.get(t, empty_wave))
                hour.update(current_at(current_rows, t))
                hrs.append(hour)
            grid = {"wind": gw, "wave": gm, "current": current_grid(current_payload)}
        apply_gust_consistency(hrs, mode)
        samples.append(dict(p, grid_cells=grid, hours=hrs))
    if any_current_number(samples):
        if CURRENT_SOURCE not in sources:
            sources = list(sources) + [CURRENT_SOURCE]
        attribution = ATTR + CURRENT_CREDIT
    else:
        attribution = ATTR
    licence = attribution + " NOAA GFS — no endorsement by NOAA implied."
    lf, le = LABELS[mode]
    if mode == "climatology":
        lf, le = lf % CLIMO_YEARS, le % CLIMO_YEARS
    baked = utc_stamp()
    requests = public_requests()
    out = {
        "schema": SCHEMA, "mode": mode, "is_forecast": mode == "forecast",
        "is_real_observation_replay": mode in ("reanalysis", "analysis"),
        "label_fr": lf, "label_en": le, "departure_date_utc": depart.isoformat(),
        "baked_utc": baked,
        "sources": sources, "source": "; ".join(sources), "attribution": attribution, "licence": licence,
        "retrieved_at": baked, "coverage": coverage_weather(samples, depart.isoformat()),
        "units": units,
        "gust_rule": (
            "wind_gusts_10m is max(provider gust, optional next-hour gust for "
            "preceding-hour-max products, instant wind). Not a unit conversion. "
            "Raw provider value is wind_gusts_10m_provider. Null stays null."
        ),
        "leg": leg.get("name") or leg_id(leg_path), "api_calls": CALLS, "samples": samples,
        "provenance": {
            "requests": requests,
            "models_returned": aggregate_models(requests),
            "baker_git_sha": git_sha(),
        },
    }
    path = pathlib.Path(out_path) if out_path else default_output(leg_path, mode, depart)
    size = write_baked(path, out)
    return out, path, size


def replay_document(doc, fetch):
    """Re-fetch provenance.requests and compare body hashes. Does not edit doc."""
    prov = doc.get("provenance") if isinstance(doc, dict) else None
    requests = prov.get("requests") if isinstance(prov, dict) else None
    if not isinstance(requests, list) or not requests:
        return {"skipped": True, "reason": "no provenance.requests", "results": []}
    results = []
    for req in requests:
        if not isinstance(req, dict):
            results.append({"match": False, "error": "request entry is not an object"})
            continue
        endpoint, query, expected = req.get("endpoint"), req.get("query"), req.get("sha256")
        if not all(isinstance(item, str) and item for item in (endpoint, query, expected)):
            results.append({"match": False, "error": "request entry missing endpoint, query, or sha256"})
            continue
        url = endpoint + "?" + query
        try:
            status, body = fetch(url)
        except (SystemExit, OSError) as exc:
            results.append({
                "endpoint": endpoint, "query": query, "match": False,
                "expected_sha256": expected, "error": str(exc),
            })
            continue
        digest = hashlib.sha256(body).hexdigest()
        results.append({
            "endpoint": endpoint, "query": query, "http_status": status,
            "expected_sha256": expected, "actual_sha256": digest,
            "match": digest == expected,
        })
    return {"skipped": False, "reason": "", "results": results}


def replay_path(path, fetch):
    path = pathlib.Path(path)
    raw = path.read_bytes()
    try:
        doc = json.loads(raw.decode("utf-8"))
    except (UnicodeError, json.JSONDecodeError):
        raise SystemExit("replay file is not JSON: %s" % path)
    report = replay_document(doc, fetch)
    if path.read_bytes() != raw:
        raise SystemExit("replay must not modify the file")
    return report


def format_replay(report):
    if report["skipped"]:
        return ["REPLAY SKIP %s" % report["reason"]]
    lines = []
    for item in report["results"]:
        if item.get("error") and "actual_sha256" not in item:
            lines.append("REPLAY ERROR %s" % item["error"])
            continue
        if item["match"]:
            lines.append("REPLAY MATCH %s %s" % (item["actual_sha256"], item["endpoint"]))
        else:
            lines.append("REPLAY DIFFER expected %s actual %s status=%s %s" % (
                item.get("expected_sha256"), item.get("actual_sha256"),
                item.get("http_status"), item.get("endpoint")))
    lines.append("REPLAY done %d/%d match; file not modified" % (
        sum(1 for item in report["results"] if item.get("match")), len(report["results"])))
    return lines


def append_request_lines(lines):
    for req in REQUESTS:
        lines.append("request %s status=%s sha256=%s duration_s=%.3f" % (
            req["endpoint"], req["http_status"], req["sha256"], req["duration_s"]))
        lines.append("query %s" % req["query"])


def legacy_identity_lines():
    lines = []
    for rel in LEGACY_FILES:
        blob = subprocess.check_output(["git", "-C", str(ROOT), "show", "%s:%s" % (LEGACY_GIT, rel)])
        current = (ROOT / rel).read_bytes()
        lines.append("sha256 %s git=%s worktree=%s match=%s bytes=%d" % (
            rel, hashlib.sha256(blob).hexdigest(), hashlib.sha256(current).hexdigest(),
            "yes" if blob == current else "NO", len(current)))
    return lines


def offline_report_lines():
    """Local evidence. Does not open a socket and does not call fetch_url_once."""
    lines = [
        "mode offline-report",
        "live_open_meteo_calls 0",
        "note Open-Meteo download not run in this report. Live --depart and live --replay are PICO-30b.",
        "size_budget_bytes %d" % SIZE_BUDGET,
        "size_budget_decision planner, 256 KB (262144 bytes) per baked file; the baker refuses to write above it",
        "legacy_git %s" % LEGACY_GIT,
    ]
    lines.extend(legacy_identity_lines())
    fixture = ROOT / "tools" / "tests" / "fixtures" / "open-meteo-recorded-body.json"
    body = fixture.read_bytes()
    digest = hashlib.sha256(body).hexdigest()
    doc = {"provenance": {"requests": [{
        "endpoint": "https://archive-api.open-meteo.com/v1/archive",
        "query": "offline-fixture=1",
        "sha256": digest,
    }]}}
    matched = replay_document(doc, lambda url: (200, body))
    mutated = replay_document(doc, lambda url: (200, body + b"\n"))
    lines.append("fixture %s sha256=%s bytes=%d match=%s" % (
        fixture.relative_to(ROOT).as_posix(), digest, len(body),
        "yes" if matched["results"][0]["match"] else "NO"))
    lines.append("fixture_mutated match=%s rewrite=no" % ("yes" if mutated["results"][0]["match"] else "no"))
    try:
        assert_budget(b"x" * (SIZE_BUDGET + 1))
    except SystemExit as exc:
        lines.append("size_budget_check PASS %s" % exc)
    else:
        lines.append("size_budget_check FAIL")
    return lines


def write_log(path, lines):
    path = pathlib.Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def default_log_path():
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    return ROOT / "tools" / "bake-logs" / ("bake-log-%s.txt" % stamp)


def build_parser():
    ap = argparse.ArgumentParser(description="Bake or replay Open-Meteo weather for one leg.")
    ap.add_argument("--leg", default=str(ROOT / "data/leg-larochelle-60nm.json"))
    ap.add_argument("--depart", help="departure date YYYY-MM-DD (UTC), past or future")
    ap.add_argument("--mode", choices=list(LABELS))
    ap.add_argument("--hours", type=int, default=48)
    ap.add_argument("--points", type=int, default=3)
    ap.add_argument("--out")
    ap.add_argument("--replay", help="re-fetch provenance requests and compare hashes; does not modify the file")
    ap.add_argument("--offline-report", action="store_true",
                    help="write a local run log (legacy hashes, fixture replay). Does not contact Open-Meteo")
    ap.add_argument("--log", help="run log path (default tools/bake-logs/bake-log-<UTC>.txt)")
    return ap


def run_args(args, lines):
    if args.offline_report:
        if args.replay or args.depart:
            raise SystemExit("--offline-report does not take --replay or --depart")
        lines.extend(offline_report_lines())
        for line in lines:
            if line.startswith("sha256 ") or line.startswith("fixture") or line.startswith("size_budget"):
                print(line)
        print("offline-report live_open_meteo_calls=0")
        return 0
    if args.replay:
        if args.depart:
            raise SystemExit("--replay does not take --depart")
        reset_run_state()
        path = pathlib.Path(args.replay)
        if not path.is_file():
            raise SystemExit("replay file not found: %s" % path)
        before = path.read_bytes()

        def counting_fetch(url):
            global CALLS
            status, body = fetch_url_once(url)
            CALLS += 1
            return status, body

        report = replay_path(path, counting_fetch)
        if path.read_bytes() != before:
            raise SystemExit("replay must not modify the file")
        text = format_replay(report)
        lines.extend(text)
        print("\n".join(text))
        return 0
    if not args.depart:
        raise SystemExit("--depart is required unless --replay or --offline-report is set")
    try:
        depart = dt.date.fromisoformat(args.depart)
    except ValueError:
        raise SystemExit("--depart must be YYYY-MM-DD")
    today = dt.datetime.now(dt.timezone.utc).date()
    mode = args.mode or pick_mode(depart, today)
    leg_path = pathlib.Path(args.leg)
    out = pathlib.Path(args.out) if args.out else default_output(leg_path, mode, depart)
    doc, path, size = bake(leg_path, depart, mode, args.hours, args.points, out, today)
    lines.append("mode bake")
    lines.append("output %s" % path)
    lines.append("schema %s" % doc["schema"])
    lines.append("bake_mode %s" % doc["mode"])
    lines.append("bytes %d" % size)
    lines.append("size_budget_bytes %d" % SIZE_BUDGET)
    lines.append("baker_git_sha %s" % (doc["provenance"]["baker_git_sha"] or "null"))
    append_request_lines(lines)
    nn = sum(1 for s in doc["samples"] for h in s["hours"]
             for k, v in h.items() if k not in ("t", "h", "gust_floored", "gust_window_aligned") and v is None)
    nf = sum(1 for s in doc["samples"] for h in s["hours"] if h.get("gust_floored"))
    print("%s -> %s | mode=%s | %d calls | %d null | %d gust floors | %d bytes" % (
        args.depart, path, mode, CALLS, nn, nf, size))
    return 0


def main(argv=None):
    args = build_parser().parse_args(argv)
    reset_run_state()
    lines = ["utc %s" % utc_stamp()]
    shown = ["python3", "tools/bake_weather.py"] + (list(argv) if argv is not None else sys.argv[1:])
    lines.append("command %s" % " ".join(shown))
    log_path = pathlib.Path(args.log) if args.log else default_log_path()
    started = time.perf_counter()
    code = 0
    try:
        code = run_args(args, lines)
    except ProviderError as exc:
        code = 1
        lines.append("ERROR %s" % exc)
        print(exc, file=sys.stderr)
    except SystemExit as exc:
        code = exc.code if isinstance(exc.code, int) else 1
        lines.append("ERROR %s" % exc)
        if not isinstance(exc.code, int):
            print(exc.code, file=sys.stderr)
    finally:
        lines.append("duration_s %.3f" % (time.perf_counter() - started))
        lines.append("api_calls %d" % CALLS)
        write_log(log_path, lines)
    return code


if __name__ == "__main__":
    sys.exit(main())
