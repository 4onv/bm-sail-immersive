# AI usage log

Log for the Agentic Workflow category. The Official Rules require the submission text to list the AI tools and models used. This file is that list for the repository. New rows are appended. Existing rows stay as written.

## Tools and models

- Grok Bot loop bots.
- Cursor Cloud agents on model grok-4.7.
- No Composer.

## Loop roles

- Planner
- Developer
- Tester
- Reviewer
- Clerk
- Coordinator, who merges

Humans hold the gates. Clément approves tags, releases, the Devpost submission and public posts.

## Log

| date | task | tool/model | what it produced |
|---|---|---|---|
| 2026-12-07 | PICO-01 | Cursor Cloud agent, model grok-4.7 | Docs skeleton: bilingual `README.md` (simulation-only disclaimer, Godot 4.7.2 build/run, data credits, judge-instructions stub), this log, `docs/DOCS-COMPLIANCE.md` from pages read the same day, `THIRD_PARTY_LICENSES`, and cross-links in `ASSETS.md`. |
| 2026-12-07 | PICO-02 | Cursor Cloud agent, model grok-4.7 | Data provenance guard: `tools/data_guard.py`, provenance labels on existing baked files (no measured value changed), the same keys in the generators, the unit test, CI steps, the Godot load check, and the Provenance fields section of `docs/DATA_SOURCES.md`. |
| 2026-12-07 | PICO-30 | Cursor Grok Build cloud agent, model grok-4.7 | Baker v2: per-leg output path, provenance requests with response hashes, replay, 256 KB budget, ocean-current variables from the Marine API docs, offline tests, and the v2 sections of `docs/DATA_SOURCES.md`. No new Open-Meteo download. Live re-bake and live replay stay with PICO-30b. |
| 2026-12-07 | PICO-05 | Cursor Grok Build cloud agent, model grok-4.7 | Missing swell no longer becomes 7 s or 270°: `SeaState.resolve` keeps the sea flat when height, period, or direction is missing, the HUD shows an EN/FR absent label when height is known but period or direction is not, plus the headless cases and the literal guard. |
| 2026-12-07 | PICO-03 | Cursor Grok Build cloud agent, model grok-4.7 | Android PICO debug export: vendored slice of `godot_openxr_vendors` 5.2.0-stable, `godot/export_presets.cfg` preset `Android PICO (debug)`, `android-debug-apk` job in `spike-ci`, licence rows, and the debug-APK subsection of `README.md`. |
| 2026-12-07 | PICO-06 | Cursor Grok Build cloud agent, model grok-4.7 | Non-positive, NaN, and non-finite wave periods count as missing in `SeaState.resolve` (flat sea, same EN/FR absent label). A finite period is not replaced by another number; 0.5 s passes through. Negative and non-finite heights are flat and absent. Finite directions wrap to [0, 360). `main.gd` guards the only data-derived divisor (`TAU * scene_t / per`). |
| 2026-12-07 | PICO-32 | Cursor Grok Build cloud agent, model grok-4.7 | `docs/DATA-LEGAL.md`: terms for the sources already in the baked files, Open-Meteo question tracker (PENDING, Answer `n/a`), and the fallback if that answer is negative or still absent on 15 Jan 2027. Provider pages read the same day are appended to `docs/DOCS-COMPLIANCE.md`. No code, data, CI, or `docs/PLAN.md` change. No new Open-Meteo download. |
| 2026-12-07 | PICO-10 | Cursor Grok Build cloud agent, model grok-4.7 | OpenXR boot in `godot/scripts/xr_boot.gd` (child of the main scene): Godot 4.7 session signals, seated Local reference space at the existing helm origin (1.25 m design value), highest refresh rate at or under 90 Hz, headless `bmsail-xr: fallback desktop`, and the README retention note (7 days). |
| 2026-12-07 | PICO-07 | Cursor Grok Build cloud agent, model grok-4.7 | Third-party notice for the debug APK: AndroidX, Kotlin stdlib, kotlinx-coroutines, NDK libc++, the Khronos OpenXR loader, `godot_openxr_vendors` 5.2.0-stable, and the Godot 4.7.2 components whose paths are inside `libgodot_android.so`. `tools/licence_guard.py --apk`, `tools/build_licence_notice.py`, and `godot/data/LICENSES.txt`. Versions that the APK does not store stay `n/a`. |
| 2026-12-07 | PICO-20 | Cursor Grok Build cloud agent, model grok-4.7 | Grey-box cockpit scene (`godot/scenes/cockpit.tscn`, `godot/scripts/cockpit_layout.gd`): named anchors from `boat_spec.gd`, estimate constants kept separate from the published LOA, beam, and draft, seated origin left at the PICO-10 design position, standing origin behind a constant and `BMSAIL_STANDING_ORIGIN`, and headless checks for load time, anchors, the 2% box, and the sail target in the desktop frustum. `docs/COCKPIT-LAYOUT.md`. |
| 2026-12-07 | PICO-12 | Cursor Grok Build cloud agent, model grok-4.7 | Performance probe `godot/scripts/perf_probe.gd` (one `bmsail-perf:` line per 5 s of wall time, from per-frame deltas), debug-only `Label3D` overlay off until Shift+F3 or menu+select, `tools/parse_perf.py` with a `synthetic_` fixture, headless format check, `docs/PERF.md`, and the `ready` to `init_ok` rename in `xr_boot.gd`. No emulator measurement. |
| 2026-12-07 | PICO-08 | Cursor Grok Build cloud agent, model grok-4.7 | Pack `godot/data/*.txt` in the debug APK (`include_filter=data/*.txt`). `Polar.speed` returns NAN when the estimated polar is not loaded, the HUD shows `n/a`, and the load logs `bmsail: polar not loaded` once. Headless cases and `tools/apk_data_guard.py` on the debug APK. |
| 2026-12-07 | PICO-21 | Cursor Grok Build cloud agent, model grok-4.7 | Home-made low-poly catamaran in `godot/scripts/boat_mesh.gd` (ArrayMesh at load, flat colours). Replaces the grey-box hull, deck and rig. PICO-20 anchors unchanged. `docs/PERF-BUDGET.md` and the headless triangle / draw-call check. No downloaded mesh. |
| 2026-12-07 | PICO-24 | Cursor Grok Build cloud agent, model grok-4.7 | Sky and sun from the baked sample: NOAA solar position in `godot/scripts/sky_sun.gd`, CC0 Poly Haven overcast HDRI (1k; the 2k file is over 4 MB), Filmic exposure 1.0, night dim with no moon, headless NOAA checks, and the `ASSETS.md` row. |
| 2026-12-08 | PICO-40 | Cursor Grok Build cloud agent, model grok-4.7 | Estimated boat motion in `godot/scripts/boat_physics.gd`: polar speed with a labelled first-order lag, assumed heel and leeway, and a wave-drag factor from baked significant wave height (missing height logs `bmsail: wave drag n/a` and uses factor 1). HUD heel and leeway in EN/FR. `docs/PHYSICS.md`. Headless checks for the four published polar points, NaN, steady state, and no extra wind multiplier. |
| 2026-12-07 | PICO-07 | Cursor Grok Build cloud agent, model grok-4.7 | Confirmed the four `n/a (to confirm)` rows against the Godot 4.7.2-stable tag and the upstream licence files, using the debug APK from spike-ci run 47766671452. HarfBuzz 14.2.0 is `ISC AND MIT-Modern-Variant AND Unicode-3.0`. ICU 78.3 is `Unicode-3.0 AND BSD-2-Clause AND BSD-3-Clause AND NAIST-2003`. glslang 16.1.0 stays `n/a (to confirm)` because `gl_types.h` matches no SPDX id; the other shipped grants are BSD-3-Clause, Apache-2.0, MIT-Khronos-old, AML-glslang, and GPL-3.0-or-later WITH Bison-exception-2.2. WOL is smbPitchShift 1.2 inside `audio_effect_pitch_shift.cpp` and has no SPDX id, so that half stays `MIT AND n/a (to confirm)`. |
| 2026-12-08 | PICO-41 | Grok Bot (PICO-Developpeur) on the box, model grok-4.7 | Helm and sheet controls: six InputMap actions (keyboard and gamepad), XR thumbstick, trigger and thumbstick-click wiring through the existing OpenXR action map, `godot/scripts/helm_input.gd` (autopilot, manual offset, yaw-rate cap, sheet with an EN/FR trim indicator and no trim-loss coefficient), 0 kn start and the speed lag on sim time in `boat_physics.gd`, headless self-tests, `docs/CONTROLS.md` and the `docs/PHYSICS.md` note. No emulator run. |
| 2026-12-08 | PICO-23 | Grok Bot (PICO-Developpeur) on the box, model grok-4.7 | Ocean on the Mobile renderer: `godot/scripts/ocean_surface.gd` (graded-grid LOD, 51 842 -> 20 808 triangles, 1 draw call), crest foam relative to the current Hs and a distance fade of the two short wave components in the home-made `ocean.gdshader`. Absent sea stays flat with foam off. No default Hs, period or direction. Headless self-tests. No downloaded asset. |
| 2026-12-08 | PICO-31 | Grok Bot (PICO-Developpeur) on the box, model grok-4.7 | Date picker from baked files only: `godot/scripts/date_picker.gd` (`SailDatePicker`), mode and EN/FR label from file metadata, stale forecast shown as a replay, labelled no-data state, world-locked date list, headless self-tests. No new weather download. |
| 2026-12-08 | PICO-22 | Grok Bot (PICO-Developpeur) on the box, model grok-4.7 | Cockpit props and helm: `godot/scripts/cockpit_props.gd` adds helm spokes and a pivot, a blank instrument pod, winches, cleats, side benches with cushions, a cockpit table and a companionway step under the existing anchors. Flat shared materials, no downloaded model. Headless self-tests. |
| 2026-12-09 | PICO-25 | Grok Bot (PICO-Developpeur) on the box, model grok-4.7 | Sail shape from the existing boom angle, bow wave and wake from the computed speed and the baked sea, home-made rigging lines in `godot/scripts/sail_wake.gd`. Wake off at 0 kn and when the sea is absent. No physics change. Headless self-tests. |
