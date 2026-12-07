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
