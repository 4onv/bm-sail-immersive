# Assets / Ressources — CC0 or home-made only

Third-party licence texts: [`THIRD_PARTY_LICENSES`](THIRD_PARTY_LICENSES).

| Asset | Origin | Licence |
|---|---|---|
| Catamaran cockpit (`godot/scenes/cockpit.tscn`, `godot/scripts/cockpit_layout.gd`) | grey-box boxes and one triangle, flat colours, generic, no builder styling. `godot/scripts/boat.gd` only yaws the boom | CC0 (home-made) |
| Ocean (`godot/shaders/ocean.gdshader`) | home-made Gerstner sum, driven by real Hs / direction / period | CC0 (home-made) |
| Sky | Godot `ProceduralSkyMaterial` (engine built-in) | MIT (Godot Engine) — [`THIRD_PARTY_LICENSES`](THIRD_PARTY_LICENSES) |
| Sound | generated at runtime (filtered noise, gain from real TWS) | CC0 (home-made) |
| Route leg, polar estimate, weather bakes | this repo's tools (see [`docs/DATA_SOURCES.md`](docs/DATA_SOURCES.md), [`docs/POLAR_SOURCES.md`](docs/POLAR_SOURCES.md)) | code Apache-2.0 ([`LICENSE`](LICENSE)); data licences in [`THIRD_PARTY_LICENSES`](THIRD_PARTY_LICENSES): Open-Meteo CC BY 4.0; Copernicus C3S ERA5 as worded in [`docs/DATA_SOURCES.md`](docs/DATA_SOURCES.md); NOAA GFS, US Government work, no endorsement by NOAA implied |
| `godot/addons/godotopenxrvendors/` | official `godotopenxrvendorsaddon.zip` from [godot_openxr_vendors 5.2.0-stable](https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.0-stable). Android arm64 libraries, the Linux x86_64 editor library, and the PICO debug AAR only. SHA-256 of that archive: `2a3958fff0de2dbdc4f1a036b5e4cfcea12ae7e45f8deebf4b45e5e9718c4e35` | MIT (`LICENSE` in that folder). `pico/LICENSE` from the same archive is Apache-2.0 |

No marketplace asset, no brand, no logo. The boat silhouette deliberately avoids a builder's signature
(hard-top, glazing, forward cockpit).
