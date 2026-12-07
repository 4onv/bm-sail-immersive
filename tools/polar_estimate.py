#!/usr/bin/env python3
"""Generate an ESTIMATED polar for a generic 46 ft cruising catamaran.

This is NOT the manufacturer's polar and is never presented as such. The shape
is a simple parametric model, calibrated on a handful of PUBLISHED sea-test
figures (docs/POLAR_SOURCES.md). Anchors that no source gives are flagged
ASSUMED in the output JSON. Stdlib only.

  v(TWA, TWS) = a(TWA) * VMAX * (1 - exp(-TWS / S0))
"""
import datetime as dt, json, math, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# --- published calibration points (see docs/POLAR_SOURCES.md for URLs) -------
P1 = (11.5, 7.8)   # beam reach (~90 deg), TWS 11.5 kn -> 7.8 kn, Code 0   [BoatNews 2025-02-24]
P2 = (14.0, 8.5)   # beam reach, TWS 14 kn -> 8.5 kn                       [BoatNews 2025-02-24]
P4 = (22.5, 8.0)   # ~55 deg TWA, TWS 20-25 kn: "over eight knots"        [YACHT 2025-11-15] (lower bound)
P5 = (22.5, 10.0)  # ~120 deg TWA, TWS 20-25 kn: "double-digit at times"   [YACHT 2025-11-15] (peak value)

# 1) VMAX and S0 from P1, P2 (a(90) = 1 by definition)
def solve_s0():
    lo, hi = 2.0, 40.0
    target = P2[1] / P1[1]
    f = lambda s: (1 - math.exp(-P2[0] / s)) / (1 - math.exp(-P1[0] / s)) - target
    for _ in range(80):
        mid = (lo + hi) / 2
        if f(lo) * f(mid) <= 0: hi = mid
        else: lo = mid
    return (lo + hi) / 2
S0 = solve_s0()
VMAX = P1[1] / (1 - math.exp(-P1[0] / S0))
sat = lambda tws: VMAX * (1 - math.exp(-tws / S0))

# 2) angle factor anchors. FIT = from a published point, ASSUMED = shape choice, no source.
A55 = (P4[1] + 0.3) / sat(P4[0])      # slightly above the published ">8 kn" lower bound
A120 = P5[1] / sat(P5[0])
ANCHORS = [(0, 0.0, "ASSUMED"), (30, 0.40, "ASSUMED"), (55, A55, "FIT:P4"), (90, 1.0, "FIT:P1,P2"),
           (120, A120, "FIT:P5"), (150, 0.82, "ASSUMED"), (180, 0.64, "ASSUMED")]

def a(twa):
    for (x0, y0, _), (x1, y1, _) in zip(ANCHORS, ANCHORS[1:]):
        if x0 <= twa <= x1: return y0 + (twa - x0) / (x1 - x0) * (y1 - y0)
    return 0.0

def v(twa, tws): return a(twa) * sat(tws)

def coverage_polar(anchors):
    """TWA span of the anchors. The TWS grid is not stored in this JSON, so it stays n/a."""
    twas = []
    for item in anchors:
        twas.append(item["twa"] if isinstance(item, dict) else item[0])
    if not twas:
        return "n/a"
    return "TWA %s..%s deg (anchors); TWS n/a" % (json.dumps(min(twas)), json.dumps(max(twas)))

TWA = [0, 30, 35, 40, 45, 50, 55, 60, 75, 90, 105, 120, 135, 150, 165, 180]
TWS = [0, 4, 6, 8, 10, 12, 14, 16, 20, 25, 30]
lines = ["# ESTIMATE for a generic 46 ft cruising catamaran. NOT the manufacturer's polar. See polar-estimate.json.",
         "TWA\\TWS;" + ";".join(str(s) for s in TWS)]
for t in TWA: lines.append(str(t) + ";" + ";".join("%.2f" % v(t, s) for s in TWS))
(ROOT / "data/polar/cruising-cat-46-estimate.csv").write_text("\n".join(lines) + "\n")

checks = [
    {"point": "TWA 90, TWS 11.5", "published": "7.8 kn (Code 0)", "estimate_kn": round(v(90, 11.5), 2), "source": "BoatNews"},
    {"point": "TWA 90, TWS 14", "published": "8.5 kn (Code 0); SAIL test: 'low 7s' with standard sails", "estimate_kn": round(v(90, 14), 2), "source": "BoatNews, SAIL"},
    {"point": "TWA 55, TWS 22.5", "published": "> 8 kn", "estimate_kn": round(v(55, 22.5), 2), "source": "YACHT"},
    {"point": "TWA 120, TWS 22.5", "published": "double-digit at times", "estimate_kn": round(v(120, 22.5), 2), "source": "YACHT"},
]
# retrieved_at below is the UTC time of a future run. The JSON shipped in the repo was not
# regenerated; its retrieved_at is the first-commit date (docs/DATA_SOURCES.md).
(ROOT / "data/polar/polar-estimate.json").write_text(json.dumps({
    "schema": "bm-sail-polar/1", "kind": "ESTIMATE", "is_manufacturer_polar": False,
    "label_fr": "Polaire ESTIMÉE (modèle simple calé sur des essais publiés), pas celle du constructeur",
    "label_en": "ESTIMATED polar (simple model calibrated on published sea tests), not the manufacturer's",
    "model": "v = a(TWA) * VMAX * (1 - exp(-TWS/S0))", "VMAX_kn": round(VMAX, 3), "S0_kn": round(S0, 3),
    "mode": "estimate",
    "source": "; ".join(c["source"] for c in checks),
    "licence": "Apache-2.0 (estimate computed by tools/polar_estimate.py from published figures, see docs/POLAR_SOURCES.md)",
    "retrieved_at": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%MZ"),
    "coverage": coverage_polar(ANCHORS),
    "units": {"twa": "deg", "a": "unitless"},
    "anchors": [{"twa": x, "a": round(y, 3), "basis": b} for x, y, b in ANCHORS],
    "calibration_checks": checks,
    "note": "Real boats run 10-20 % below VPP polars in sea tests (Yachting World 2026-06-30); not applied here."}, indent=1))
print("S0=%.2f VMAX=%.2f  a55=%.3f a120=%.3f" % (S0, VMAX, A55, A120))
for c in checks: print(c["point"], "->", c["estimate_kn"], "| published:", c["published"])
print("max over grid: %.2f kn" % max(v(t, s) for t in TWA for s in TWS))
