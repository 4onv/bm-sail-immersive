# Data licences, Open-Meteo tracker, fallback

Read on **2026-12-07**. Every terms sentence below is tied to a provider page that was opened that day. A blockquote is the page's words. Text outside a blockquote is this repository's record. This note does not change baked files, credits in the scene, code, CI, or [`PLAN.md`](PLAN.md).

## Résumé

Les sources déjà dans l'application (Open-Meteo, ERA5 et ERA5-Ocean via Open-Meteo, GFS et GFS-Wave, MFWAM, route NAVIGUIDE) restent sous les licences citées plus bas, avec l'URL et la date de lecture. La question envoyée à Open-Meteo le 6 décembre 2026 à 23:42 (heure de Toronto) est **PENDING**. La section Answer vaut `n/a` : aucune réponse n'est rédigée ici. En attendant, l'application ne livre que le JSON déjà cuit, sans appel en direct, avec le crédit CC BY sur le HUD. Aucun nouveau téléchargement Open-Meteo (PICO-30b attend la réponse ou un go explicite). Si la réponse est négative ou toujours absente au moment de préparer la version candidate (release candidate) : (a) GFS / GFS-Wave publics NOAA, fichiers GRIB2, décodeur absent donc point ouvert, sans nouvelle dépendance ; (b) ERA5 direct au Climate Data Store, compte CDS = porte, go explicite de Clément ; (c) ne garder que les modes qu'une source permise couvre, et marquer les autres `n/a`. Clément décide pour chaque porte. La boucle enregistre.

## Sources in use today

Taken from [`DATA_SOURCES.md`](DATA_SOURCES.md) and the four baked files `data/baked/weather-*.json` (the same bytes under `godot/data/`). Schema `bm-sail-weather/1` only. No schema v2 bake is in the tree. `meteofrance_currents` / SMOC is a baker path described in `DATA_SOURCES.md` and is not a source in these four files. The estimated polar is not a weather provider and is not added here.

The same attribution string is stored on every bake:

> Weather data by Open-Meteo.com (CC BY 4.0). ERA5: Copernicus Climate Change Service / ECMWF (doi:10.24381/cds.adbb2d47). Waves: ERA5-Ocean (C3S), GFS-Wave (NOAA NCEP), MFWAM (Meteo-France, generated using E.U. Copernicus Marine Service Information). GFS: NOAA NCEP.

The `licence` field is that string plus ` NOAA GFS — no endorsement by NOAA implied.` That last sentence is this repository's label (`tools/bake_weather.py`). It is not a quotation of a NOAA page. The NWS wording is quoted in the GFS row.

On screen, `godot/scripts/main.gd` puts one line on the HUD for every weather file:

> Open-Meteo.com (CC BY 4.0) · ERA5/C3S · NOAA GFS

There is no separate Credits control in `godot/` on this commit. The README has a Credits list. The URL `https://open-meteo.com/` is in [`THIRD_PARTY_LICENSES`](../THIRD_PARTY_LICENSES), not on the HUD line.

| Source | What these files use | Licence | Attribution text in the app | Terms URL (read 2026-12-07) |
|---|---|---|---|---|
| Open-Meteo APIs | All four bakes. Endpoints named in `DATA_SOURCES.md`: archive, historical-forecast, forecast, marine. The scene loads the JSON and does not call the API. | Free API: non-commercial, under 10'000 calls/day, 5'000/hour, 600/minute. Data: CC BY 4.0, plus the model-provider credit below. | HUD line above. Bake string starts `Weather data by Open-Meteo.com (CC BY 4.0).` | https://open-meteo.com/en/terms and https://open-meteo.com/en/licence and https://creativecommons.org/licenses/by/4.0/legalcode.en |
| ERA5 via Open-Meteo | `reanalysis` and `climatology` wind. Sources string: `ERA5 (Open-Meteo Historical Weather API)`. | Open-Meteo CC BY 4.0 for the API data, and the C3S licence for the Copernicus product. DOI `10.24381/cds.adbb2d47` resolves to the CDS dataset "ERA5 hourly data on single levels from 1940 to present". | Bake: `ERA5: Copernicus Climate Change Service / ECMWF (doi:10.24381/cds.adbb2d47).` HUD: `ERA5/C3S`. | https://doi.org/10.24381/cds.adbb2d47 and https://cds.climate.copernicus.eu/datasets/reanalysis-era5-single-levels?tab=overview and https://cds.climate.copernicus.eu/licences/licence-to-use-copernicus-products |
| ERA5-Ocean | `reanalysis` and `climatology` waves. Sources string: `ERA5-Ocean waves (Open-Meteo Marine API)`. | Same DOI. Open-Meteo lists ERA5-Ocean as global, 0.5°, hourly, 1940 to present, and points the acknowledgement at that DOI. The CDS overview gives ocean waves at 0.5°. | Inside the bake wave sentence: `ERA5-Ocean (C3S)`. | https://open-meteo.com/en/docs/marine-weather-api and the two CDS URLs in the ERA5 row |
| GFS | `analysis` wind (`GFS archived runs`) and `forecast` wind (`GFS forecast`). | Open-Meteo CC BY 4.0 for the API copy. Open-Meteo's licence page links NOAA NCEP to the NWS disclaimer. NWS: public domain, no implied endorsement. | Bake: `GFS: NOAA NCEP.` Plus the repository label `NOAA GFS — no endorsement by NOAA implied.` HUD: `NOAA GFS`. | https://open-meteo.com/en/licence and https://www.weather.gov/disclaimer |
| GFS-Wave | `analysis` waves (`GFS-Wave archived`). `forecast` waves are stored as `Best-match wave forecast (Open-Meteo Marine API)`. The file does not name which wave model that call returned. | Same Open-Meteo and NWS pages. Open-Meteo's marine table has a global NCEP GFS Wave row, 0.25°, hourly, 16-day forecast length. | Bake wave sentence includes `GFS-Wave (NOAA NCEP)`. | https://open-meteo.com/en/docs/marine-weather-api and https://www.weather.gov/disclaimer |
| MFWAM | Named in the bake attribution. The four `sources` arrays do not say the selected wave model was MFWAM. Forecast waves stay "best-match" without a model name in the file. | Open-Meteo asks for the Copernicus Marine acknowledgement and prints two DOIs on that sentence. The marine licence requires that acknowledgement. | Bake: `MFWAM (Meteo-France, generated using E.U. Copernicus Marine Service Information).` | https://open-meteo.com/en/docs/marine-weather-api and https://marine.copernicus.eu/user-corner/service-commitments-and-licence |
| NAVIGUIDE route | `data/source-route-naviguide-81369d7.geojson`, first 60 nm written into `data/leg-larochelle-60nm.json`. | Repository code licence: MIT or Apache-2.0, at the user's option. The leg file's own `licence` is `MIT/Apache-2.0`. | Leg `source`: `NAVIGUIDE naviguide-simulator/public/route.geojson @81369d7 (own work, MIT/Apache-2.0)`. The HUD weather line does not repeat this. | https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/README.md and https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/LICENSE and https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/LICENSE-APACHE |

### Open-Meteo terms and CC BY 4.0

Free API, https://open-meteo.com/en/terms (read 2026-12-07):

> By using the Free API for non-commercial use you agree to following terms:
>
> * Less than 10'000 API calls per day, 5'000 per hour and 600 per minute.
> * You may only use the free API services for non-commercial purposes.
> * You accept to the CC-BY 4.0 licence, as specified in the licence conditions.

The same page's comparison table lists a monthly limit of `300.000 calls / month` on the Free / Open-Access column. The page's own examples of non-commercial use include "Private or non-profit websites or apps that do not have subscriptions or advertising." Its examples of commercial use include "Websites or apps that have subscriptions or display advertisements" and "Commercial products or promotional activities." Those are the page's examples. This note does not pick one of them for the hackathon entry. That is the pending question.

Data licence, https://open-meteo.com/en/licence (read 2026-12-07):

> API data are offered under Attribution 4.0 International (CC BY 4.0)

> You must include a link next to any location Open-Meteo data are displayed, for example:

```
<a href="https://open-meteo.com/">
	Weather data by Open-Meteo.com
</a>
```

The same page says API data may be shared and adapted, with credit, a link to the licence, and an indication if changes were made, "not in any way that suggests the licensor endorses you or your use."

CC BY 4.0 legal code, https://creativecommons.org/licenses/by/4.0/legalcode.en (read 2026-12-07), section 3(a): if you share the material you retain the creator identification supplied with it, indicate modifications, and indicate the licence with its text or a URI. Section 2(a)(6): nothing in the licence is permission to suggest endorsement.

The HUD line names Open-Meteo and CC BY 4.0 and does not contain a URL. This PR leaves the HUD as it is.

### ERA5 and ERA5-Ocean

https://doi.org/10.24381/cds.adbb2d47 (read 2026-12-07) resolves to https://cds.climate.copernicus.eu/datasets/reanalysis-era5-single-levels?tab=overview. That overview says:

> ERA5 is the fifth generation ECMWF reanalysis for the global climate and weather for the past 8 decades. Data is available from 1940 onwards.

> ERA5 provides hourly estimates for a large number of atmospheric, ocean-wave and land-surface quantities.

The data-description table on that page includes `File format | GRIB`, temporal coverage `1940 to present`, and horizontal resolution `0.5° x 0.5° (ocean waves)` for the reanalysis. The `?tab=licence` URL returned this overview on the same read, so the licence text was taken from the licence page below, not from that tab.

https://cds.climate.copernicus.eu/licences/licence-to-use-copernicus-products (read 2026-12-07), "Licence to use Copernicus Products (rev. 12)", version 1.2 (November 2019). Licensor: the European Union, represented by ECMWF. Clause 1.4.2 names the Copernicus Climate Change Service (C3S). Clause 4.1:

> This Licence is free of charge, worldwide, non-exclusive, royalty free and perpetual.

Clause 5.1.1, for a communication of the product to the public, the following or any similar notice:

> 'Generated using Copernicus Climate Change Service information [Year]'

Clause 5.1.2, for adapted or modified products:

> 'Contains modified Copernicus Climate Change Service information [Year]'

Clause 5.1.3: any such publication or distribution shall state that neither the European Commission nor ECMWF is responsible for any use that may be made of the Copernicus information or data it contains.

Open-Meteo's licence page lists "Weather reanalysis [...] from Copernicus Climate Change Service C3S" and links the same licence (the HTML page read here; the page also links a PDF copy).

Marine API, https://open-meteo.com/en/docs/marine-weather-api (read 2026-12-07). The data-source table row `ERA5-Ocean` is global, spatial resolution `0.5° (~50 km)`, temporal resolution hourly, forecast length `-`, data availability `1940 to present`. Citation section:

> ERA5-Ocean wave reanalysis: generated using Copernicus Climate Change Service information (https://doi.org/10.24381/cds.adbb2d47)

> All users of Open-Meteo data must provide a clear attribution to the providers of the models they use as well as a reference to Open-Meteo.

The overview does not list the GRIB variable names for `wave_height` or a swell split. `DATA_SOURCES.md` already says ERA5-Ocean does not split swell in the Open-Meteo response, and a missing swell stays `null`. This note does not add a variable inventory.

### GFS and GFS-Wave

Open-Meteo's licence page links "Atmospheric, ensemble and wave forecasts from NOAA NCEP" to https://www.weather.gov/disclaimer (link seen on that page, 2026-12-07). The disclaimer (read 2026-12-07):

> The information on National Weather Service (NWS) Web pages are in the public domain, unless specifically noted otherwise, and may be used without charge for any lawful purpose so long as you do not: 1) claim it is your own (e.g., by claiming copyright for NWS information -- see below), 2) use it in a manner that implies an endorsement or affiliation with NOAA/NWS, or 3) modify its content and then present it as official government material.

The repository label `NOAA GFS — no endorsement by NOAA implied.` is the short form already stored on each bake. The quoted sentence above is the NWS text.

Marine API table, same marine page: `NCEP GFS Wave`, global, `0.25° (~25 km)`, hourly, forecast length `16 days`, data availability `June 2024`.

### MFWAM

Same marine citation section (read 2026-12-07):

> MeteoFrance MFWAM waves, SMOC currents and tides, and sea surface temperature: generated using E.U. Copernicus Marine Service Information (https://doi.org/10.48670/moi-00017, https://doi.org/10.48670/moi-00016)

The two DOIs are printed together on that sentence. This note does not assign one DOI to MFWAM and the other to SMOC or sea-surface temperature. SMOC is not in the shipped bakes.

https://marine.copernicus.eu/user-corner/service-commitments-and-licence (read 2026-12-07), clause 2.4(a), for a value-added product or derivative work:

> "Generated using E.U. Copernicus Marine Service Information; insert DOIs links here"

The bake uses that phrase and does not include the DOI links. Credits in the files stay as they are.

https://help.marine.copernicus.eu/en/articles/4444611-citing-copernicus-marine-products-and-services (read 2026-12-07) repeats the derivative-work acknowledgement and says the licence agreement is the reference when the article and the licence differ.

https://donneespubliques.meteofrance.fr/?fond=dossier&id_dossier=1 (read 2026-12-07) is the page Open-Meteo's licence page links for Météo-France. The extracted text names "La licence Ouverte d'Etalab (pour les données libres d'accès)" and does not name MFWAM. This note does not apply the Etalab licence to MFWAM.

### NAVIGUIDE route

https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/README.md (read 2026-12-07), License section:

> Code is MIT or Apache-2.0, at your option. Data keeps the licence named above, or the one in the data sheet.

https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/LICENSE (read 2026-12-07) is the MIT licence, copyright line `Copyright (c) 2026 Berry-Mappemonde`, including:

> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction

and the condition that the copyright notice and the permission notice be included in all copies or substantial portions of the software.

https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/LICENSE-APACHE (read 2026-12-07) is the Apache License Version 2.0, January 2004, `http://www.apache.org/licenses/`. Section 2 grants a copyright licence to reproduce and distribute the Work. Section 4(a) requires that recipients receive a copy of the licence.

https://github.com/Berry-Mappemonde/NAVIGUIDE/blob/main/naviguide-simulator/DATA_SOURCES.md (read 2026-12-07) does not name `public/route.geojson`. It states a licence only when the repository names one.

https://github.com/Berry-Mappemonde/NAVIGUIDE/commit/81369d7bf92a78b41f19332373b4e5a8edf300d8 (read 2026-12-07) is the commit `81369d7`. Its file list includes `naviguide-simulator/public/route.geojson`. The leg `source` string in this repository calls that file own work under MIT/Apache-2.0. No other licence for that file was on the data sheet.

## Open-Meteo question tracker

### Question

[`PLAN.md`](PLAN.md) records times in America/Toronto. This PR does not edit that file. The decision row, quoted:

> 6 Dec 2026, 23:42 | Clément | Sent an email to info@open-meteo.com asking whether baked Open-Meteo data in a free app entered in a prize hackathon counts as non-commercial. **Answer: PENDING.**

The PICO-32 brief asks this note to track whether a hackathon entry by a non-profit association may ship baked Open-Meteo data in a public APK. The email body was not opened for this note. The brief's sentence is the question the tracker holds. It is not a quotation of the email.

### Status

**PENDING**

### Answer

Section dated 2026-12-07.

n/a

A later PR writes the provider's reply in this section, verbatim. Until that reply is in the repository, the answer stays `n/a`.

## Meanwhile

Baked JSON only. `tools/bake_weather.py` states that `--depart` and `--replay` contact Open-Meteo, and that this repository does not do that while the commercial-use answer is pending. [`DATA_SOURCES.md`](DATA_SOURCES.md) states that the live re-bake and the live replay are PICO-30b, and that PICO-30 shipped no new download.

No new Open-Meteo download in this PR. PICO-30b stays gated on a recorded answer in the section above, or on an explicit go from Clément.

CC BY credit stays on the HUD line quoted above. A Credits panel is not a control in `godot/` on commit `bf0848f`. The bake `attribution` string is the text that panel shows when it exists. [`PLAN.md`](PLAN.md) places "EN/FR HUD with credits" in wave 4. This PR does not build the panel and does not change the HUD.

## Fallback if the answer is negative or still absent

Condition with no date: this fallback applies if the Open-Meteo answer is negative or still absent when the release candidate is prepared. No freeze date is set here.

If the Answer section is still `n/a`, or the recorded answer says the baked Open-Meteo data may not ship in the public APK, the association uses one of the options below. Clément chooses. This note records the options.

### (a) NOAA GFS and GFS-Wave from NOAA

Distribution pages read 2026-12-07:

- NOMADS, https://nomads.ncep.noaa.gov/ : the data-set table lists `GFS 0.25 Degree` and `GFS Wave`, each with a grib filter and https, frequency `6 hours`.
- NCO product list, https://www.nco.ncep.noaa.gov/pmb/products/gfs/ : GFS global grids "Available in GRIB2", file names such as `gfs.tCCz.pgrb2.0p25.fFFF`. The GFSwave section ("GFSwave (replaced Multi-Grid WW3 03/22)") lists global `gfswave.tCCz.0p25.fxxx.grib2` as "Available in GRIB2", inventory `FH00-384`.
- NCEI, https://www.ncei.noaa.gov/products/weather-climate-models/global-forecast : "The NOAA Open Data Dissemination (NODD) program provides gridded high resolution (0.25°- and 0.5°) analysis and forecast data in a trailing 30-day window." The 0.25° forecast row is `3-hourly, +000 to +384 hours`, parameter sets including `pgrb2`. The same page describes a longer NCEI archive at 0.5° and 1°.
- NODD program, https://www.noaa.gov/information-technology/open-data-dissemination : "The NOAA Open Data Dissemination (NODD) Program provides public access to NOAA's open data on commercial cloud platforms".

File format: GRIB2, from the NCO sentences and the `.grib2` / `pgrb2` names. `tools/bake_weather.py` is Python standard library (`json`, `urllib`, no decoder). A stdlib-only baker cannot decode GRIB2. **Open item:** a GRIB2 decoder. This PR does not add a dependency.

| | |
|---|---|
| Licence | NWS disclaimer quoted above: public domain unless specifically noted otherwise, no charge for any lawful purpose, no implied endorsement or affiliation with NOAA/NWS. |
| Attribution text | Project line to show if this option is chosen: `NOAA NCEP GFS / GFS-Wave. Public-domain NWS information. No endorsement or affiliation with NOAA/NWS.` The constraint is the quoted disclaimer, not this line. |
| Account | The NOMADS, NCEI, NODD, and NWS pages read here do not ask for an account or a key. No file was downloaded for this note. |
| Effort | Select GRIB2 fields, decode them, write the existing JSON schema, leave a missing field `null`. No package is added until a later PR after an explicit go. |
| Modes | `forecast` (GFS wind and GFS-Wave; NCO lists GFSwave through forecast hour 384, and the marine table says 16 days). `analysis` for a departure inside the NODD trailing 30-day window. `reanalysis` and `climatology` stay on ERA5 / ERA5-Ocean, which this option does not replace. The shipped reanalysis departure `2026-07-14` is outside a 30-day window on 2026-12-07. |

### (b) C3S ERA5 from the Climate Data Store

Dataset and licence: the overview and the Copernicus licence quoted above. File format on the overview: **GRIB** (the table does not say GRIB2). The same decoder gap applies. This PR does not add a dependency.

https://cds.climate.copernicus.eu/how-to-api (read 2026-12-07):

> If you do not have an account yet, please register

The same page tells a logged-in user to copy a personal access token into the CDS API client configuration, and:

> One must **agree to the Terms of Use** of a dataset before downloading any data out of it. This step must be done manually from the dataset page

The example client on that page is `cdsapi`, installed with pip. That install is a new dependency. It is not added here.

| | |
|---|---|
| Licence | Licence to use Copernicus Products, clauses 4 and 5 quoted above. |
| Attribution text | Unmodified redistribution: `Generated using Copernicus Climate Change Service information [Year]`. A median or a unit conversion is a modified product: `Contains modified Copernicus Climate Change Service information [Year]`. Either way, state that neither the European Commission nor ECMWF is responsible for any use that may be made of the Copernicus information or data it contains. Keep the DOI `10.24381/cds.adbb2d47`. |
| Account | **Yes. [GATE] new CDS account, explicit go from Clément.** This note does not create an account, does not accept the dataset terms, and does not request a token. |
| Effort | After that go: accept the dataset terms, retrieve GRIB, decode it, map fields onto the existing JSON keys, keep a missing field `null`. Which GRIB parameters match `wave_height` and the swell split was not on the overview page. That inventory is an open item. |
| Modes | `reanalysis` wind and the ocean-wave quantities the dataset describes, and `climatology` computed from those past years. `forecast` and the last-7-days GFS `analysis` are GFS products. The overview says ERA5 is updated daily with a latency of about 5 days, so a "today" forecast is not this dataset. |

### (c) Last resort

Ship only the modes a permitted source covers. Label the others `n/a`. That label is already what the HUD prints when a provider value is missing (`DATA_SOURCES.md`).

| Permitted source | Modes that can keep a number | Modes labelled `n/a` |
|---|---|---|
| (a) only | `forecast`, and `analysis` inside the NOAA window stated above | `reanalysis`, `climatology` |
| (b) only | `reanalysis`, `climatology` | `forecast`, `analysis` |
| Neither | None of the four weather modes | All four weather modes |

The NAVIGUIDE leg does not depend on Open-Meteo. Its licence row is unchanged. No account. The scene work is the `n/a` label on the uncovered weather modes, in a later PR. This PR does not change the scene.

## Decision owner

Clément decides every gated item: the Open-Meteo answer's consequence, any new Open-Meteo download (PICO-30b), a CDS account, a GRIB decoder dependency, and which fallback ships. The loop records the decision in this file. The loop does not make it.

The planner keeps this note current at each wave close: status, the Answer section (`n/a` or the reply, verbatim), and, when the release candidate is prepared, whether the answer is still absent.

## Open items

1. Open-Meteo answer: **PENDING**. Answer section: `n/a`.
2. GRIB2 (NOAA) and GRIB (CDS ERA5) cannot be decoded by the stdlib baker. No dependency in this PR.
3. CDS account and dataset-terms acceptance: **[GATE]**, Clément.
4. ERA5 GRIB variable names for the wave fields the app stores: not on the overview page read on 2026-12-07.
5. HUD line has no URL. The Open-Meteo licence page asks for a link next to displayed data. Credits stay unchanged in this PR.
6. MFWAM bake credit has the Copernicus Marine phrase and does not include the DOI links. Credits stay unchanged in this PR.
7. Météo-France public-data page read on 2026-12-07 does not name MFWAM.
