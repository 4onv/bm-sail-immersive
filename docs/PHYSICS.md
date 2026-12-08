# Boat physics

This is a simulation, not a navigation aid. It does not predict a safe course, a time of arrival, or how a real boat will move. Missing inputs stay `n/a`. The polar remains the labelled estimate in `godot/data/cruising-cat-46-estimate.txt` (`data/polar/polar-estimate.json`, `docs/POLAR_SOURCES.md`). It is not a manufacturer's polar.

`godot/scripts/boat_physics.gd` (`BoatPhysics`) is a `RefCounted` script. It does not enter the scene tree. `main.gd` calls `step` at the existing speed site and adds the heel angle to the boat node's `rotation.z`. The hull script does not integrate motion.

## Step

`BoatPhysics.step(state, twa_deg, tws_kn, hs_m, dt_s)`

| Output | Meaning |
|---|---|
| `speed_kn` | Lagged speed through the water. `NaN` if the wind is missing, true wind speed is negative, or the polar table is empty. |
| `polar_kn` | `Polar.speed(twa, tws)` for that same true wind. No coefficient is applied to the wind. |
| `wave_factor` | Multiplier on the polar sample. Never above 1. |
| `heel_deg` | Estimated heel. Positive lifts local +X (starboard side up, heel to port). |
| `leeway_deg` | Estimated leeway. Added to the heading to form the track. The heading itself is not changed. |
| `tws_kn` | The `tws_kn` argument, copied. |
| `sim_dt_s` | `dt_s * SIM_TIME_SCALE` when `dt_s` is finite and positive, otherwise 0. |
| `distance_nm` | `speed_kn * sim_dt_s / 3600` when the speed is finite, otherwise 0. |

`main.gd` still multiplies sim time and distance by the existing voyage `time_scale` (default 120, keys `[` and `]`). That clock is not inside `BoatPhysics`. Visual motion stays `speed_kn` converted with the existing `0.514444` m/s per knot, times the frame `dt`, with no voyage scale.

## Speed

The polar sample is bilinear interpolation already implemented in `polar.gd`. This script does not replace that loader.

A previous speed that is not finite has no history, so the first finite sample is the target. A finite previous speed, including 0, moves by a first-order lag on the fixed sub-step:

`v = target + (v - target) * exp(-h / SPEED_LAG_S)`

`target` is `polar_kn * wave_factor`. The result is then clamped so it is never above `polar_kn` and never negative. The lag cannot raise the boat above the polar sample. A drop in wind is capped at the new polar sample on the same sub-step, then the lag continues down toward `target` when the wave factor is below 1.

`NaN` speed stores `NaN` and that frame's distance is 0. The HUD prints `n/a`.

## Constants

| Name | Value | Basis |
|---|---|---|
| `SUBSTEP_S` | 0.05 s | Fixed physics sub-step (20 Hz). Not a measured boat time. A frame is split into slices of this length. A shorter remainder waits until the next frame. The loop is capped at 4000 slices so a bad `dt` cannot spin. |
| `SIM_TIME_SCALE` | 1.0 | Default. Multiplies sim time and distance only. Not a wind factor. |
| `SPEED_LAG_S` | 4.0 s | ASSUMED. No acceleration time is published in `docs/POLAR_SOURCES.md` or `boat_spec.gd`. |
| `WAVE_DRAG_K` | 6.0 | ASSUMED. No wave-drag coefficient is published. |
| `HEEL_PEAK_DEG` | 5° | ASSUMED clamp. No heel angle is published. |
| `HEEL_TWS_REF_KN` | 14 kn | ASSUMED scale. 14 kn is the published sea-test wind at about 90° TWA. It is not a measured heel. |
| `LEEWAY_PEAK_DEG` | 6° | ASSUMED clamp. No leeway angle is published. |
| `LEEWAY_ZERO_TWA_DEG` | 120° | ASSUMED shape. 120° is a published speed-test angle, not a published leeway. |
| `LEEWAY_TWS_REF_KN` | 10 kn | ASSUMED. More leeway in lighter air, never above the clamp. |
| `LEEWAY_TWS_FLOOR_KN` | 1 kn | ASSUMED denominator floor. Not a measured wind. |

Published figures used as scales, not as new measurements:

| Figure | Value | Where |
|---|---|---|
| LWL | 13.42 m | `boat_spec.gd`, `docs/POLAR_SOURCES.md` |
| Beam | 7.35 m | same, cited only as context for the small heel clamp |
| Displacement | 17 656 kg | same |
| TWA 90° / TWS 11.5 kn | 7.8 kn | published sea test, already in the polar table |
| TWA 90° / TWS 14 kn | 8.5 kn | published sea test, already in the polar table |
| TWA 55° / TWS 22.5 kn | at least 8 kn | published lower bound; the table's estimate is 8.3 kn |
| TWA 120° / TWS 22.5 kn | 10.0 kn | value recorded in `polar-estimate.json` |

### Wave drag

`wave_factor = 1 / (1 + WAVE_DRAG_K * (hs_m / LWL_M)^2)`

The factor is never above 1, so waves never add speed. Significant wave height `hs` comes from the baked sample.

- `hs` finite and `>= 0`: the formula. `hs = 0` is calm data, factor 1, no log.
- `hs` missing (not finite, or negative): factor 1.0 and one process-wide log line `bmsail: wave drag n/a`. No sea is invented.

### Heel

`magnitude = HEEL_PEAK_DEG * sin(|TWA|) * min(1, (TWS / HEEL_TWS_REF_KN)^2)`, then clamped to `HEEL_PEAK_DEG`.

Wind from starboard (`TWA > 0`) returns a positive angle. `main.gd` adds `deg_to_rad(heel_deg)` to `boat.rotation.z` after the existing wave roll. Godot's `rotation.z` is roll in radians; positive roll lifts local +X.

### Leeway

`magnitude = LEEWAY_PEAK_DEG * max(0, (LEEWAY_ZERO_TWA_DEG - |TWA|) / LEEWAY_ZERO_TWA_DEG) * min(1, LEEWAY_TWS_REF_KN / max(TWS, LEEWAY_TWS_FLOOR_KN))`, then clamped to `LEEWAY_PEAK_DEG`.

Wind from starboard returns a negative angle. `main.gd` keeps `rotation.y` on the route heading and moves the boat along `heading + leeway_deg`. Leeway shifts the track, not the heading. It is not applied to voyage distance.

## What is not in the model

- No multiplier on true wind. Baked `wind_speed_10m` is passed through. An ERA5 factor of 1.05 is not used.
- The rejected unattributed polar table (peak 15.15 kn) is not in this repository.
- No manufacturer's polar and no brand or builder name.
- Gusts are shown on the HUD and are not a second speed.
- Voyage `time_scale` is the existing user clock. It is not a hidden physics factor.

## HUD

The speed line stays `Vitesse (polaire ESTIMÉE)` / `Speed (ESTIMATED polar)`. Heel and leeway use `Gîte (ESTIMÉE)` / `Heel (ESTIMATED)` and `Dérive (ESTIMÉE)` / `Leeway (ESTIMATED)`. A value that is not finite is `n/a`.
