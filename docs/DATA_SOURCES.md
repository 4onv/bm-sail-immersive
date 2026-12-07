# Weather and sea data / Données vent et mer

All baked by `tools/bake_weather.py` from the **Open-Meteo** public APIs (no key, no account),
data licence **CC BY 4.0**. Open-Meteo's FREE API is **non-commercial** and < 10 000 calls/day
(https://open-meteo.com/en/terms, read 2026-12-06): the app bakes JSON in the repo, so the viewer makes
no live call. Attribution is stored in every baked file (`attribution`) and shown in the scene.

| Departure date | Mode (`mode`) | Wind | Waves | Label shown in scene |
|---|---|---|---|---|
| ≥ 7 days in the past | `reanalysis` | ERA5 (`archive-api`, `models=era5`) | ERA5-Ocean (`marine-api`, `models=era5_ocean`; no swell split → `n/a`) | Past replay · ERA5 reanalysis |
| last 7 days | `analysis` | GFS archived runs (`historical-forecast-api`, `gfs_seamless`) | GFS-Wave (`ncep_gfswave025`) | Recent replay · archived GFS runs |
| today … +15 days | `forecast` | GFS (`api`, `gfs_seamless`) | best-match wave model | GFS forecast (≤ 16 d) |
| > +15 days | `climatology` | median of the same dates over the last 10 full years (ERA5) | same, ERA5-Ocean | **CLIMATOLOGY · NOT a forecast** |

Rules: a value the provider does not return stays `null` and the HUD prints `n/a`; nothing is interpolated in time
beyond the hourly steps; the speed is zero if the wind is missing. Wave heights are real model values at the
nearest grid cell (stored under `grid_cells`), not sea-state observations at the boat. Not for navigation.

Known data quirk, kept as delivered: the GFS gust can be below the mean wind in some hours.

Route leg: first 60 nm of the NAVIGUIDE maritime route (`data/source-route-naviguide-81369d7.geojson`,
copy of `naviguide-simulator/public/route.geojson`, MIT/Apache-2.0).

## Wind vs gust (baker rule, 6 Dec 2026)

Open-Meteo applies the same `wind_speed_unit` to `wind_speed_10m` and `wind_gusts_10m`
(verified on 2026-12-06 in kn, km/h and m/s). The earlier cases of “gust < mean wind”
were **not** a unit bug. Official docs: Forecast/GFS `wind_speed_10m` is Instant,
`wind_gusts_10m` is “Preceding hour max”; Historical/ERA5 gusts are “Instant” of the
indicated hour. An instant wind at time T can exceed the preceding-hour gust ending
at T when the wind is rising, and ERA5 can also return a lower instant gust.

The baker therefore stores the raw provider value in `wind_gusts_10m_provider` and
sets `wind_gusts_10m` to the max of that value, the next hour’s gust (Forecast/GFS
only, to cover the hour after T) and the instant wind. That is a consistency floor,
not a new observation. A missing provider gust stays `null` / `n/a`.

## Provenance fields

`tools/data_guard.py` (CI, after the brand guard) scans `data/baked/*.json`, `data/polar/*.json`, `data/leg-*.json` and `godot/data/*.json`. It fails if any of the five keys below is missing, if `retrieved_at` is not ISO-8601 UTC, if a numeric field has no declared unit, or if a `godot/data/` copy is not byte-identical to its `data/` source. `WeatherStore.load_file` refuses a weather file that fails the same five-key check; the headless self-test asserts it on every baked weather file and on the leg.

| Key | Meaning in the files shipped here |
|---|---|
| `source` | Weather: the existing `sources` list joined with `"; "` (`sources` is unchanged). Leg: the existing `source` string. Polar: `calibration_checks[].source` joined the same way. |
| `licence` | Weather: the existing `attribution` text, then `NOAA GFS — no endorsement by NOAA implied`. Open-Meteo is CC BY 4.0. ERA5 wording already in the repo: Copernicus Climate Change Service / ECMWF (doi:10.24381/cds.adbb2d47). Leg: `MIT/Apache-2.0`, the licence stated in its `source` string. Polar: `Apache-2.0 (estimate computed by tools/polar_estimate.py from published figures, see docs/POLAR_SOURCES.md)`. |
| `retrieved_at` | Weather: the existing `baked_utc` value (same instant). Leg and polar had no date in the file. Their `retrieved_at` is the committer date of the first commit that added them, `83a5ada` (`git log -1 --diff-filter=A --format=%cI`), `2026-12-06T23:44:39-05:00`, written in UTC as `2026-12-07T04:44:39Z`. A later run of `make_leg.py` or `polar_estimate.py` stamps the time of that run instead. These files were not regenerated for this change. |
| `mode` | Weather: unchanged (`reanalysis`, `analysis`, `forecast`, `climatology`). Leg: `route`. Polar: `estimate`. |
| `coverage` | Taken only from values already in the file. Weather: along-track `nm` of the first and last sample, plus the first and last `t`, or for climatology the `h` index range and `departure_date_utc` (no absolute sample time is stored). Leg: min/max of `nm`, `lat` and `lon` on `points`. Polar: min/max of `anchors[].twa`. The TWS grid is not in the JSON, so that part is `n/a`. |

A numeric field is accepted when its key ends with `_kn`, `_nm`, `_deg`, `_utc`, `_hpa`, `_km`, `_mm`, `_ft`, `_kg`, `_m` or `_s`, when that key (or a longer dotted path such as `grid_cells.wind`) is in the file's `units` map, or when the key is on the guard's count allow-list (`api_calls`, `h`). A `units` value of `unitless` marks a dimensionless factor (`anchors[].a`). Booleans and JSON `null` are not measurements. Lat/lon and Open-Meteo grid-cell coordinates are decimal degrees. Wind speeds and gusts, including `wind_gusts_10m_provider`, are knots (`wind_speed_unit=kn`). Wave and swell heights are metres, periods are seconds, and directions are `deg (from)`, matching the units map the baker already wrote.
