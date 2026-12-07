#!/usr/bin/env python3
"""Bake REAL wind and sea along a leg for a chosen departure date (past or future).

No API key, no account, stdlib only. Never invents a value: a variable the
provider does not return stays null and the app shows "n/a".

Modes (chosen from the date unless --mode is given), see docs/DATA_SOURCES.md:
  reanalysis   departure >= 7 days ago        ERA5 wind + ERA5-Ocean waves
  analysis     last 7 days                    GFS archived runs (Historical Forecast API)
  forecast     today .. today+15 days         GFS wind + GFS-Wave (+ best-match waves)
  climatology  beyond +15 days                median of the same dates, 10 past years (ERA5);
                                              labelled "climatologie", NOT a forecast
Data via Open-Meteo (CC BY 4.0, free non-commercial API). Attribution is
written into every output file and must stay visible in the scene.
"""
import argparse, datetime as dt, json, math, pathlib, statistics, sys, time, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
UA = "bm-sail-immersive-spike/0.0 (Association Berry-Mappemonde; contact via GitHub)"
URL_ARCHIVE = "https://archive-api.open-meteo.com/v1/archive"
URL_HISTFC = "https://historical-forecast-api.open-meteo.com/v1/forecast"
URL_FC = "https://api.open-meteo.com/v1/forecast"
URL_MARINE = "https://marine-api.open-meteo.com/v1/marine"
WIND_VARS = "wind_speed_10m,wind_direction_10m,wind_gusts_10m"
WAVE_VARS = "wave_height,wave_direction,wave_period,swell_wave_height,swell_wave_direction,swell_wave_period"
ATTR = ("Weather data by Open-Meteo.com (CC BY 4.0). ERA5: Copernicus Climate Change Service / ECMWF "
        "(doi:10.24381/cds.adbb2d47). Waves: ERA5-Ocean (C3S), GFS-Wave (NOAA NCEP), MFWAM "
        "(Meteo-France, generated using E.U. Copernicus Marine Service Information). GFS: NOAA NCEP.")
# Licence label copied from ATTR, plus the NOAA non-endorsement line required on every bake.
LICENCE = ATTR + " NOAA GFS — no endorsement by NOAA implied."
# Units proven by this baker. Do not add a key whose unit this file does not establish.
# - wind_speed_unit=kn covers wind_speed_10m, wind_gusts_10m and wind_gusts_10m_provider.
# - direction / wave_height / period are the categories already written below; swell_* fields
#   come from the same marine request, which has no separate unit parameter.
# - lat, lon and grid_cells.{wind,wave} are decimal degrees (leg GeoJSON coordinates, and the
#   Open-Meteo latitude/longitude of the grid cell).
# - nm is the along-track nautical mile taken from the leg.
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
}
ERA5_LAG_DAYS = 7
FC_MAX_DAYS = 15
CLIMO_YEARS = 10
CALLS = 0

def get(url, params):
    global CALLS
    q = url + "?" + urllib.parse.urlencode(params)
    for attempt in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(q, headers={"User-Agent": UA}), timeout=30) as r:
                CALLS += 1
                return json.load(r)
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf8", "replace")[:200]
            if e.code == 429 or e.code >= 500:
                time.sleep(2 ** attempt * 3); continue
            raise SystemExit("HTTP %s %s" % (e.code, body))
        except OSError:
            time.sleep(2 ** attempt * 2)
    raise SystemExit("network failure: " + url)

def sample_points(leg, n):
    pts = leg["points"]; total = pts[-1]["nm"]; out = []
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
    h = payload.get("hourly", {})
    return {t: {n: (h.get(n) or [None] * len(h["time"]))[i] for n in names} for i, t in enumerate(h.get("time", []))}

def wind_marine(lat, lon, start, end, mode):
    base = {"latitude": lat, "longitude": lon, "start_date": start, "end_date": end,
            "wind_speed_unit": "kn", "timezone": "UTC"}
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
    return rows(w, WIND_VARS.split(",")), rows(m, WAVE_VARS.split(",")), src, (w.get("latitude"), w.get("longitude")), (m.get("latitude"), m.get("longitude"))

def circ_mean(degs):
    s = sum(math.sin(math.radians(d)) for d in degs); c = sum(math.cos(math.radians(d)) for d in degs)
    return None if (s == 0 and c == 0) else round((math.degrees(math.atan2(s, c)) + 360) % 360, 1)

def climatology(lat, lon, depart, hours):
    """Median/circular-mean per hour-of-window over the last CLIMO_YEARS full years (ERA5 + ERA5-Ocean)."""
    wind, wave = {}, {}
    last_year = dt.date.today().year - 1
    for y in range(last_year - CLIMO_YEARS + 1, last_year + 1):
        d0 = depart.replace(year=y) if not (depart.month == 2 and depart.day == 29) else dt.date(y, 2, 28)
        d1 = d0 + dt.timedelta(days=(hours // 24) + 1)
        base = {"latitude": lat, "longitude": lon, "start_date": d0.isoformat(), "end_date": d1.isoformat(),
                "wind_speed_unit": "kn", "timezone": "UTC"}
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

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--leg", default=str(ROOT / "data/leg-larochelle-60nm.json"))
    ap.add_argument("--depart", required=True, help="departure date YYYY-MM-DD (UTC), past or future")
    ap.add_argument("--mode", choices=list(LABELS))
    ap.add_argument("--hours", type=int, default=48)
    ap.add_argument("--points", type=int, default=3)
    ap.add_argument("--out")
    a = ap.parse_args()
    depart = dt.date.fromisoformat(a.depart); today = dt.datetime.now(dt.timezone.utc).date()
    mode = a.mode or pick_mode(depart, today)
    leg = json.load(open(a.leg)); pts = sample_points(leg, a.points)
    end = depart + dt.timedelta(days=(a.hours // 24))
    samples, sources = [], []
    for p in pts:
        if mode == "climatology":
            wi, mi = climatology(p["lat"], p["lon"], depart, a.hours)
            hrs = [dict(h=i, **wi.get(i, {}), **mi.get(i, {})) for i in range(a.hours)]
            sources = ["ERA5 (Open-Meteo Historical Weather API)", "ERA5-Ocean waves (Open-Meteo Marine API)"]
            grid = {"wind": None, "wave": None}
        else:
            w, m, sources, gw, gm = wind_marine(p["lat"], p["lon"], depart.isoformat(), end.isoformat(), mode)
            ts = sorted(w)[:a.hours]
            hrs = [dict(t=t + "Z", **w[t], **m.get(t, {n: None for n in WAVE_VARS.split(",")})) for t in ts]
            grid = {"wind": gw, "wave": gm}
        apply_gust_consistency(hrs, mode)
        samples.append(dict(p, grid_cells=grid, hours=hrs))
    lf, le = LABELS[mode]
    if mode == "climatology": lf, le = lf % CLIMO_YEARS, le % CLIMO_YEARS
    baked = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%MZ")
    out = {
        "schema": "bm-sail-weather/1", "mode": mode, "is_forecast": mode == "forecast",
        "is_real_observation_replay": mode in ("reanalysis", "analysis"),
        "label_fr": lf, "label_en": le, "departure_date_utc": depart.isoformat(),
        "baked_utc": baked,
        "sources": sources, "source": "; ".join(sources), "attribution": ATTR, "licence": LICENCE,
        "retrieved_at": baked, "coverage": coverage_weather(samples, depart.isoformat()),
        "units": dict(UNITS),
        "gust_rule": (
            "wind_gusts_10m is max(provider gust, optional next-hour gust for "
            "preceding-hour-max products, instant wind). Not a unit conversion. "
            "Raw provider value is wind_gusts_10m_provider. Null stays null."
        ),
        "leg": leg["name"], "api_calls": CALLS, "samples": samples,
    }
    path = pathlib.Path(a.out) if a.out else ROOT / ("data/baked/weather-%s-%s.json" % (mode, depart.isoformat()))
    path.write_text(json.dumps(out, separators=(",", ":")))
    nn = sum(1 for s in samples for h in s["hours"] for k, v in h.items() if k not in ("t", "h", "gust_floored", "gust_window_aligned") and v is None)
    nf = sum(1 for s in samples for h in s["hours"] if h.get("gust_floored"))
    print("%s -> %s | mode=%s | %d calls | %d null | %d gust floors | %d bytes" % (a.depart, path.name, mode, CALLS, nn, nf, path.stat().st_size))

if __name__ == "__main__":
    main()
