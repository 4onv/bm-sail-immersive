# Boat figures and polar / Chiffres du bateau et polaire

The app presents the boat as a « 46 ft cruising catamaran (generic illustration) »
/ « catamaran de croisière 46 pieds (illustration générique) ». No production-model
name or logo appears in the app, the UI, the video or the store text.

Dimensions and the estimated polar are taken from **published specifications and
sea tests of a production 46 ft cruising catamaran**. The detailed source list
(URLs, dates, quotes) is kept by the association, outside this repository.

Retrieved 2026-12-06 (America/Toronto). No figure below is invented; anchors
without a published test are marked ASSUMED in `data/polar/polar-estimate.json`.

## Published dimensions (scale only) — `godot/scripts/boat_spec.gd`

| Figure | Value |
|---|---|
| LOA | 13.9 m (45 ft 7 in) |
| LWL | 13.42 m (44 ft) |
| Beam | 7.35 m (24 ft 1 in) |
| Draft | 1.65 m (5 ft 5 in) |
| Displacement (light) | 17 656 kg (38 925 lb) |
| Sail area | 140.5 m² (1 512 sq ft) |
| Theoretical hull speed | 8.9 kn |

## Published sea-test speeds used to calibrate the ESTIMATED polar

| Point | Published figure (used as) |
|---|---|
| ~90° TWA, TWS 11.5 kn | 7.8 kn (with a downwind reaching sail) |
| ~90° TWA, TWS 14 kn | 8.5 kn (same sail); a separate test with standard sails reported “low 7s” (cross-check, not fitted) |
| ~55° TWA, TWS 20–25 kn | “over eight knots” (lower bound) |
| ~120° TWA, TWS 20–25 kn | “double-digit at times” |
| Real vs predicted | a published trial ran below the maker’s predicted polar (e.g. late 6s where the prediction was > 8 kn) |

A maker-published VPP polar **diagram** (graph, not a table) exists. It is not
digitised here. An unattributed 46 ft polar CSV shipped as a local default in
NAVIGUIDE has no recorded provenance and peaks at 15.15 kn, well above every
published figure above; it is **not** reused.

## Result: ESTIMATE, labelled as such

`data/polar/cruising-cat-46-estimate.csv` and `polar-estimate.json` (model, fitted
constants, which anchors are FIT and which are ASSUMED). The app shows
“Speed (ESTIMATED polar)”. It is never presented as the manufacturer’s polar.
