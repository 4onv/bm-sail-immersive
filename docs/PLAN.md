# BM Sail Immersive — task plan (PICO loop)

This is the task list for the **second** PICO Space Program submission (immersive sailing).
It is **not** the BI Escales loop plan (`/workspace/escales-loop/` is never edited from this work).

Harbor Spatial stays frozen on the Android track. This project does not touch that repository.
Times below are America/Toronto.

## DECISIONS

| When | Who | Decision |
|---|---|---|
| 6 Dec 2026, afternoon–evening | Clément (t715u, t718u) | Second PICO submission, not a replacement of Harbor Spatial. New repo. App opens in the cockpit; port diagnostics only at stops. Custom generic 46 ft cruising catamaran, CC0 or home-made assets only. Dimensions and behaviour may follow **published** figures of a production 46 ft cruising catamaran, with the source list kept by the association (not in the public repo). Wind and sea from real data, source and date always visible. Departure date movable on the calendar, past and future (replay / GFS forecast / climatology clearly labelled, never invented). Start the free technical spike as soon as possible. |
| 6 Dec 2026, 22:59–23:05 | Executor (spike S0) | **Engine:** Godot 4.7 first (free, no account), Unity Personal as fallback if Godot does not run in the official PICO emulator. **Track:** Unity track (Official Rules: Godot is allowed and judged there). **Data:** baked JSON in the repo, no live call required for the jury. **Polar:** estimated polar calibrated on published sea tests; the unattributed 46 ft polar CSV shipped as a local default in NAVIGUIDE was **rejected** (no recorded provenance; peak 15.15 kn, well above every published sea-test figure). **Licence:** Apache-2.0 for original code (same family as NAVIGUIDE). **Proposed repo:** `Berry-Mappemonde/bm-sail-immersive`, public, licence visible in the GitHub About section. Not created yet. |
| 6 Dec 2026, 23:22 | Clément (t720u) | Agreed in principle with Godot first / Unity fallback, and with not creating the GitHub repo yet, **but** required a verification of the official rules and hackathon resources **before any Mac install or repo creation**: « oui, mais vérifie les règles et les ressources du hackathon d'abord ». |
| 6 Dec 2026, 23:22+ | Clément (t721u) | The S0 desktop frame looks ugly. Next iteration must raise visual quality (modelled cockpit and hull, HDRI lighting, better ocean) while still meeting the emulator performance criteria. |
| 6 Dec 2026, 23:30+ | Executor (verification pass, this document) | Live official sources confirm the plan still holds (Godot first, Unity fallback, Unity track, baked data), with the nuances listed in `/workspace/ideation/pico-immersif-2026-12-06/spike-plan.md` § « Vérification règles et ressources ». No Mac install and no GitHub repo in this pass. Success criterion 5 is the automated brand guard. Success criterion 6: **S5 is gated** on a recorded S4 measurement table **and** Clément’s go logged in this DECISIONS section. |
| 6 Dec 2026, 23:43 | Clément (t725u « A », confirmed by t726u « oui ») | **GO** on the card: « J'installe Godot 4.7.2 et son plugin PICO sur ton Mac, avec un nouveau keystore, et je crée le dépôt public Berry-Mappemonde/bm-sail-immersive sous licence Apache-2.0 ? ». Authorises S1 tooling on the Mac (Godot 4.7.2, Android export templates, `godot_openxr_vendors` 5.2.0-stable; reuse Harbor's JDK/SDK/pico-cli/emulator unchanged; no Unity), a new release keystore generated on the box only, and creation of the **public** repo with Apache-2.0. The S4 table is still empty: this go covers repo creation and the skeleton push, not an engine decision. |
| 6 Dec 2026, 23:42 | Clément | Sent an email to info@open-meteo.com asking whether baked Open-Meteo data in a free app entered in a prize hackathon counts as non-commercial. **Answer: PENDING.** Until it arrives the app ships baked JSON only (no live API call by the jury), with CC BY 4.0 credit on screen. |

## Tasks

### PICO-S0 — Skeleton (box, no sign-in)
Status: **done** (6 Dec 2026), later hardened the same day (brand-free docs, gust consistency, CI workflow, this plan).
Godot 4.7 project, baked weather (four modes), estimated polar, headless self-test, local git only, not pushed.

### PICO-S1 — Tooling on Clément’s Mac
Status: **go given 6 Dec 2026 23:43 (t725u/t726u)**; in progress.
Install Godot 4.7.2 (macOS), Android export templates (~1.3 GB), `godot_openxr_vendors` 5.2.0-stable (Godot 4.6+, includes 4.7), reuse the existing Android SDK/JDK 17 from Harbor. New signing key (never Harbor’s). Do not run the official Unity setup prompt unless we take the Unity fallback. See the install list in `spike-plan.md`.

### PICO-S2 — Official PICO emulator run
Status: **blocked** on S1.
Install the signed or debug APK in the official standalone PICO Emulator (PICO OS 6). Ten-minute run, crash log, screenshots, frame-time / fps log. Video and screenshots must come from the emulator (headset recordings are excluded from judging — official FAQ, 6 Dec 2026).

### PICO-S3 — Date picker and visual pass
Status: **queued**.
Free past/future date control in VR. Visual quality pass (modelled cockpit and hull, HDRI sun/sky, ocean foam/wake, readable HUD) within the S2 performance budget. See `spike-plan.md` § « Qualité visuelle ».

### PICO-S4 — Engine decision
Status: **blocked** on S2 (and S3 if already started).
Record a measurement table in this file (fps average, 95th-percentile frame time, ANR yes/no, crash buffer, HUD legible on a 1080p capture, four weather modes). Then choose Godot or Unity Personal.

**S4 measurement table (to be filled after the emulator run):**

| Metric | Target | Result | Notes |
|---|---|---|---|
| Emulator + PICO OS versions | official standalone, latest stable at install time | _pending_ | |
| ANR in 10 min (incl. cold start) | none | _pending_ | |
| `adb logcat -b crash` | empty | _pending_ | |
| Average fps / 95p frame time | ≥ 30 fps / < 50 ms | _pending_ | |
| HUD + source/date legible on 1080p capture | yes | _pending_ | |
| Four weather modes, correct labels | yes | _pending_ | |
| Brand guard on unpacked APK | PASS | _pending_ | |

### PICO-S5 — Create and publish the GitHub repo
Status: **gate partly lifted 6 Dec 2026 23:43**: repo creation and skeleton push authorised (t725u/t726u). Still required before any engine decision or submission:
1. The S4 table above is filled with measured (not guessed) figures, and
2. Clément’s explicit go is logged as a new row in DECISIONS, with date and wording.

Proposed settings when that go is recorded: `Berry-Mappemonde/bm-sail-immersive`, **public**, licence **Apache-2.0** visible in the About section, no force-push of a default branch after it exists. If the repo must stay private for a while, add `@picospaceprogram-judge` as a read-only collaborator before submission.

## Success criteria (spike)

1. APK installs in the official emulator; no ANR in 10 minutes; empty crash buffer.
2. Fluidity: average ≥ 30 fps and 95th-percentile frame time < 50 ms over 2 minutes (emulator figures, labelled as such).
3. HUD and source/date label legible on a 1080p YouTube-style capture (text height ≥ 4 % of the frame).
4. Changing the date changes the mode, the label and the values; no invented figures (`n/a` when the provider is silent). Headless self-test must PASS, including gust ≥ wind when both are present.
5. **Brand guard:** `python3 tools/brand_guard.py` (and the Godot self-test, which calls it) scans the whole tree, and later the unpacked APK, for builder/charter brand names and fails on any hit. Must stay PASS.
6. **S5 gate:** repo creation or first push happens only after the recorded S4 table and Clément’s logged go (see PICO-S5).
