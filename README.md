# BM Sail Immersive — SPIKE (not published, name provisional)

EN — Spike for a second PICO Space Program entry: a cockpit-view sailing experience aboard a generic 46 ft
cruising catamaran, driven by REAL wind and sea (past replay, GFS forecast, or clearly-labelled climatology).
Source, mode and date are always on screen. Zero invented data. Free tools only. No third-party branding.

FR — Spike d'une seconde soumission PICO : une navigation immersive depuis le cockpit d'un catamaran de croisière
générique de 46 pieds, avec vent et mer RÉELS (rejeu du passé, prévision GFS, ou climatologie étiquetée).
Source, mode et date toujours visibles. Aucune donnée inventée. Outils gratuits seulement. Aucune marque tierce.

## Run
```bash
python3 tools/make_leg.py                       # leg from the NAVIGUIDE route (no network)
python3 tools/bake_weather.py --depart 2027-05-15   # any date, past or future (no key)
python3 tools/polar_estimate.py                 # ESTIMATED polar from published test figures
tools/sync_godot_data.sh                        # copy data into godot/data
python3 tools/brand_guard.py                    # fail if a builder/brand name is in the tree or an APK
godot --path godot                              # Godot 4.7.x ; ←/→ date, L language, space pause
godot --headless --path godot --script tests/selftest.gd
```
See `docs/` (including the task list `docs/PLAN.md`), `ASSETS.md`. Code: Apache-2.0 (`LICENSE`).
Frozen/related repos are untouched (read-only copy of one route file). Nothing in this folder is pushed
until Clément records a go after the S4 emulator measurements (see `docs/PLAN.md`).
