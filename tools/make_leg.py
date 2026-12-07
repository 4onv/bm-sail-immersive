#!/usr/bin/env python3
"""Cut the first N nautical miles of the NAVIGUIDE maritime route into a short leg.

Input : data/source-route-naviguide-81369d7.geojson (copy of NAVIGUIDE
        naviguide-simulator/public/route.geojson, MIT/Apache-2.0, commit 81369d7).
Output: data/leg-larochelle-60nm.json   (stdlib only, no network)
"""
import datetime as dt, json, math, pathlib, sys

R_NM = 3440.065
ROOT = pathlib.Path(__file__).resolve().parents[1]
LEG_NM = float(sys.argv[1]) if len(sys.argv) > 1 else 60.0

def hav(a, b):
    la1, lo1, la2, lo2 = map(math.radians, (a[1], a[0], b[1], b[0]))
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 2 * R_NM * math.asin(math.sqrt(h))

def coverage_leg(points):
    """Bounding extent of nm/lat/lon already on the points. No time is stored, so none is added."""
    def rng(key):
        vals = [p[key] for p in points if isinstance(p, dict) and p.get(key) is not None]
        if not vals:
            return "n/a"
        return "%s..%s" % (json.dumps(min(vals)), json.dumps(max(vals)))
    if not points:
        return "n/a"
    return "nm %s; lat %s; lon %s" % (rng("nm"), rng("lat"), rng("lon"))

def bearing(a, b):
    la1, lo1, la2, lo2 = map(math.radians, (a[1], a[0], b[1], b[0]))
    y = math.sin(lo2 - lo1) * math.cos(la2)
    x = math.cos(la1) * math.sin(la2) - math.sin(la1) * math.cos(la2) * math.cos(lo2 - lo1)
    return (math.degrees(math.atan2(y, x)) + 360) % 360

src = json.load(open(ROOT / "data/source-route-naviguide-81369d7.geojson"))
feat = next(f for f in src["features"] if f["properties"].get("type") == "maritime")
coords = feat["geometry"]["coordinates"]
pts, cum = [coords[0]], [0.0]
for c in coords[1:]:
    d = hav(pts[-1], c)
    if cum[-1] + d >= LEG_NM:
        t = (LEG_NM - cum[-1]) / d
        pts.append([pts[-1][0] + t * (c[0] - pts[-1][0]), pts[-1][1] + t * (c[1] - pts[-1][1])])
        cum.append(LEG_NM)
        break
    pts.append(c); cum.append(cum[-1] + d)
out = {
    "schema": "bm-sail-leg/1",
    "name": "La Rochelle - first %.0f nm of the NAVIGUIDE maritime route" % LEG_NM,
    "from": feat["properties"]["from"],
    "source": "NAVIGUIDE naviguide-simulator/public/route.geojson @81369d7 (own work, MIT/Apache-2.0)",
    # Licence phrase is the one already stated in `source`. A fresh run stamps retrieved_at
    # at generation time. The file shipped in the repo was not regenerated; its retrieved_at
    # is the first-commit date (docs/DATA_SOURCES.md).
    "licence": "MIT/Apache-2.0",
    "retrieved_at": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%MZ"),
    "mode": "route",
    "length_nm": round(cum[-1], 2),
    "points": [{"lon": round(p[0], 5), "lat": round(p[1], 5), "nm": round(n, 2),
                "course_deg": round(bearing(p, pts[i + 1]), 1) if i + 1 < len(pts) else None}
               for i, (p, n) in enumerate(zip(pts, cum))],
    "units": {"lat": "deg", "lon": "deg", "nm": "nm"},
}
out["coverage"] = coverage_leg(out["points"])
(ROOT / "data/leg-larochelle-60nm.json").write_text(json.dumps(out, indent=1))
print("leg points:", len(pts), "length nm:", out["length_nm"])
