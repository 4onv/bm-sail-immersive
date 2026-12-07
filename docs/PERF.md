# Performance lines

The scene prints one `bmsail-perf:` line per wall-clock window. The default window is 5 seconds. The headless self-test shortens `window_s` on the probe. That self-test line checks the format. It is not an emulator measurement, and it is not an S4 result.

Nothing in this file is a measured frame rate, draw count, or memory size. A value the probe cannot read is the token `n/a`. It is not printed as `0`.

## Line format

One space after the prefix. Then space-separated `key=value` tokens, in this order:

```
bmsail-perf: window_s=<seconds> frames=<count> avg_fps=<fps> avg_frame_ms=<ms> p95_frame_ms=<ms> max_frame_ms=<ms> draw_calls=<count|n/a> primitives=<count|n/a> static_memory_bytes=<bytes|n/a> xr_active=<yes|no|n/a> refresh_hz=<hz|n/a>
```

The keys are:

| Key | Meaning |
| --- | --- |
| `window_s` | Seconds of monotonic time from `Time.get_ticks_usec()` between the start of the window and the line. Three decimal places. `n/a` when that span is not finite or rounds to `0.000`. |
| `frames` | Count of `_process` deltas that were finite and greater than 0 in the window. |
| `avg_fps` | `frames / window_s` using the unrounded span. Not `Engine.get_frames_per_second()`. `n/a` when there is no positive frame count or no positive span. |
| `avg_frame_ms` | Mean of those deltas, in milliseconds. |
| `p95_frame_ms` | Nearest-rank 95th percentile of those deltas, in milliseconds. Sort ascending, rank = ceil(0.95 × n), 1-based. |
| `max_frame_ms` | Maximum of those deltas, in milliseconds. |
| `draw_calls` | `RenderingServer.get_rendering_info(RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)` on the last recorded frame. |
| `primitives` | `RenderingServer.get_rendering_info(RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)` on that same frame. This is points, lines, or triangles, not a triangle count. |
| `static_memory_bytes` | `OS.get_static_memory_usage()` in bytes. |
| `xr_active` | `yes`, `no`, or `n/a`, from `xr_boot.gd`. |
| `refresh_hz` | OpenXR display refresh rate from `xr_boot.gd`, or `n/a`. |

`draw_calls` and `primitives` are `n/a` when `DisplayServer.get_name()` is `headless`, or when `Engine.get_frames_drawn()` is below 2. Godot returns `0` from `get_rendering_info()` until two frames have been rendered, and a headless server returns dummy values, so that `0` is not a count. After two rendered frames on a real display server, a later `0` is the count Godot reported.

`static_memory_bytes` is `n/a` outside a debug build (the method only works there) and when the call returns a non-positive number.

`xr_active` is `no` when OpenXR init fell back to the desktop camera, `yes` when the interface is initialized, and `n/a` when boot has not run. `refresh_hz` is `n/a` when the interface is missing or the rate is not a positive finite number. The local variable that used to be named `ready` in `xr_boot.gd` is `init_ok`. It still means the same `is_initialized() or initialize()` result.

Times that are not finite, or that format as `0.000`, are `n/a`.

## Debug overlay

Debug builds (`OS.is_debug_build()`) add a small `Label3D` on the cockpit camera. It is world-space text, not a `Control` and not a `CanvasLayer`. It is hidden until one of these combos:

- keyboard: Shift+F3
- one controller: `menu_button` and `select_button` both down (the action map binds those names; this does not change the date or language buttons)

Release binaries never create that node, because `OS.is_debug_build()` is false there. This repository's only export preset is `Android PICO (debug)`. There is no release preset and no release APK (signed release export is PICO-04, not done). A release-export check of the overlay is `n/a` for that reason.

The label shows English and French together. There is no translation catalogue in the project. A single-language catalogue is PICO-42. Until the first window closes, every figure on the label is `n/a`.

The log line is printed in debug and release. The overlay is the part that stays out of release.

## Capture

Desktop and the headless self-test write the line to stdout with `print()`.

On Android, Godot 4.7.2 sends that print through `AndroidLogger` in `platform/android/os_android.cpp`, which calls `__android_log_vprint` with the tag `godot`. The filter that matches that tag is:

```bash
adb logcat -s godot
```

`adb` is the SDK `platform-tools` binary. Debug exports flush stdout on every print. A release export flushes stdout on exit, which is why a release capture would not show lines until the process ends. No release export is produced here.

Save the log and pass it to the parser:

```bash
adb logcat -s godot > perf-log.txt
python3 tools/parse_perf.py perf-log.txt
python3 tools/parse_perf.py perf-log.txt --budget
python3 tools/parse_perf.py perf-log.txt --budget --json perf-log.json
```

The parser keeps only `bmsail-perf:` lines. It prints Markdown rows for average fps, 95th-percentile frame time, max frame time, draw calls, triangles, and duration covered. Average fps is the sum of `frames` divided by the sum of `window_s`. It does not average the `avg_fps` tokens and it does not turn a missing token into 0. Triangles are `n/a`: the log has `primitives`, which Godot defines as points, lines, or triangles.

The 95th-percentile row is an upper bound, labelled `95p frame time upper bound (ms)`. It is the maximum of the per-window `p95_frame_ms` values, and only when every window has a numeric value. Each window p95 is a nearest rank, so at least 95% of that window's frames are at or under it, and therefore at least 95% of the session's frames are at or under the maximum. The session nearest-rank p95 is at most that maximum. The row says `upper bound` in the notes. It is not presented as the exact session percentile. If any window p95 is missing, the bound is `n/a`.

`--budget` prints PASS or FAIL only for the targets written in `docs/PLAN.md` (average at least 30 fps, 95th-percentile frame time under 50 ms, duration of 2 minutes). `p95_frame_ms_lt_50` is PASS when the upper bound is under 50 ms, FAIL when every window p95 is at least 50 ms (then the session p95 is also at least 50 ms), and `n/a` when the log does not decide it: a missing window p95, or a mix of windows under 50 ms and windows at or over 50 ms. ANR and the crash buffer (`adb logcat -b crash`) are `n/a`. Draw calls, triangles, and max frame time have no target in that file, so their budget rows are `n/a`. The association's full RULES §9 text is not in this repository. The parser does not invent a target for it.

A fixture whose file name contains `synthetic_` is labelled `Synthetic fixture. Not a measurement.` The unit test fixture is `tools/tests/fixtures/synthetic_perf_log.txt`.

`python3 -m unittest discover -s tools/tests` already runs `tools/tests/test_parse_perf.py`. The spike-ci workflow is unchanged.

The S4 table in `docs/PLAN.md` stays empty until a real emulator log is parsed. This document does not fill it.
