# Rehearse a clip from a baked simulation

Use the tools from the repository root with Python 3. They read the shipped weather files and use their mode labels, provider credits and units.

```sh
python tools/replay_brief.py --list
python tools/replay_windows.py data/baked/weather-forecast-2026-12-10.json --min-wind 10 --hours 3
```

For the 30 nm sample, the shipped forecast has a four-frame clip beginning at frame 0. Open it as a standalone HTML file.

```sh
python tools/replay_brief.py data/baked/weather-forecast-2026-12-10.json --nm 30 --start 0 --frames 4 --format html --output clip.html
```

Choose a metric, move the frame slider, jump to its peak, or find a missing value. The graph breaks at missing readings. The hourly table and printable summary preserve the selected mode.

To compare the same place and relative hours in two departures, run:

```sh
python tools/compare_replays.py data/baked/weather-reanalysis-2026-07-14.json data/baked/weather-climatology-2027-05-15.json --nm 30 --start 0 --frames 4
```

The difference is the second bake minus the first. Each departure keeps its own time labels. Counts show how many frame pairs had both values available. Use `--json` to see each pair. Climatology uses its numbered hours. The tool reports simulated conditions for demo preparation only.

## Verification

A time-compressed recording can use a WebVTT subtitle track with the original mode and conditions on every frame. Set the seconds per frame to match the edited clip.

```sh
python tools/replay_cues.py data/baked/weather-forecast-2026-12-10.json --nm 30 --frames 4 --seconds-per-frame 3 --output clip.vtt
```

```sh
python -m unittest discover -s tools/tests -p test_replay_brief.py
```
