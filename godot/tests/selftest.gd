extends SceneTree
## Headless self-test:  godot --headless --path godot --script tests/selftest.gd
func _init() -> void:
	var ok := true
	ok = _brand_guard() and ok
	var p := Polar.new()
	ok = ok and p.load_csv("res://data/cruising-cat-46-estimate.txt")
	var checks := {"beam 11.5": [90.0, 11.5, 7.8], "beam 14": [90.0, 14.0, 8.5], "55deg 22.5": [55.0, 22.5, 8.3], "120deg 22.5": [120.0, 22.5, 10.0]}
	for k in checks:
		var c: Array = checks[k]
		var v := p.speed(c[0], c[1])
		var good := absf(v - c[2]) < 0.35
		print("polar ", k, " -> ", "%.2f" % v, " expected ~", c[2], " ", "OK" if good else "FAIL")
		ok = ok and good
	for f in WeatherStore.list_baked():
		var s := WeatherStore.new()
		var loaded := s.load_file(f)
		if not loaded:
			print("FAIL load ", f.get_file())
		ok = ok and loaded
		ok = _provenance_ok(s.data, f.get_file()) and ok
		print(f.get_file(), " mode=", s.mode(), " forecast=", s.is_forecast(), " tws@mid=", s.at(30.0, 12.0, "wind_speed_10m"), " hs@mid=", s.at(30.0, 12.0, "wave_height"), " swell=", s.at(30.0, 12.0, "swell_wave_height"))
		ok = ok and not s.label("fr").is_empty() and not s.label("en").is_empty()
		ok = _gusts_ok(s, f.get_file()) and ok
	ok = _provenance_ok(_read_json("res://data/leg-larochelle-60nm.json"), "leg-larochelle-60nm.json") and ok
	ok = _sea_state() and ok
	ok = _xr_fallback() and ok
	print("SELFTEST ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

func _sea_state() -> bool:
	var ok := true
	# (hs, per, dir) -> absent, rendered hs. The first three are incomplete.
	var cases := [
		[1.2, NAN, 290.0, true, 0.0],
		[1.2, 8.0, NAN, true, 0.0],
		[NAN, NAN, NAN, true, 0.0],
		[1.2, 8.0, 290.0, false, 1.2],
	]
	for c in cases:
		var hs := float(c[0])
		var per := float(c[1])
		var dir := float(c[2])
		var r := SeaState.resolve(hs, per, dir)
		var good := bool(r["absent"]) == bool(c[3]) and is_equal_approx(float(r["hs"]), float(c[4]))
		if not bool(c[3]):
			good = good and is_equal_approx(float(r["per"]), per) and is_equal_approx(float(r["dir"]), dir)
		good = good and _not_invented(float(r["per"]), per, 7.0)
		good = good and _not_invented(float(r["dir"]), dir, 270.0)
		print("sea (", hs, ", ", per, ", ", dir, ") absent=", r["absent"], " hs=", r["hs"], " ", "OK" if good else "FAIL")
		ok = ok and good
	# 7 s / 270° are legal only when the baked sample actually contains them.
	var from_data := SeaState.resolve(1.2, 7.0, 270.0)
	var data_ok := not bool(from_data["absent"]) and is_equal_approx(float(from_data["hs"]), 1.2) and is_equal_approx(float(from_data["per"]), 7.0) and is_equal_approx(float(from_data["dir"]), 270.0)
	print("sea data 7.0/270.0 passthrough ", "OK" if data_ok else "FAIL")
	ok = ok and data_ok
	var heights: Array[float] = [NAN, 0.0, 1.2, 3.5]
	var periods: Array[float] = [NAN, 0.0, 4.0, 7.0, 8.0, 12.5]
	var dirs: Array[float] = [NAN, 0.0, 90.0, 180.0, 270.0, 290.0]
	for h in heights:
		for p in periods:
			for d in dirs:
				var r2 := SeaState.resolve(h, p, d)
				# Period <= 0 is missing. Negative or non-finite height is missing.
				# A non-finite direction is missing. Zero height stays usable.
				var expect_absent := (not is_finite(h) or h < 0.0) or (not is_finite(p) or p <= 0.0) or (not is_finite(d))
				var grid_ok := bool(r2["absent"]) == expect_absent
				if expect_absent:
					grid_ok = grid_ok and is_equal_approx(float(r2["hs"]), 0.0)
				else:
					grid_ok = grid_ok and is_equal_approx(float(r2["hs"]), h) and is_equal_approx(float(r2["per"]), p) and is_equal_approx(float(r2["dir"]), d)
				if not is_nan(p):
					grid_ok = grid_ok and is_equal_approx(float(r2["per"]), p)
				grid_ok = grid_ok and _not_invented(float(r2["per"]), p, 7.0)
				grid_ok = grid_ok and _not_invented(float(r2["dir"]), d, 270.0)
				if not grid_ok:
					print("FAIL sea grid ", h, " ", p, " ", d, " -> ", r2)
					ok = false
	if ok:
		print("sea grid OK (no synthesized 7.0 s or 270.0 deg)")
	ok = _period_guard() and ok
	var hud := [
		["en", 1.2, NAN, 290.0, "Sea state: data absent"],
		["fr", 1.2, NAN, 290.0, "État de la mer : données absentes"],
		["en", 1.2, 8.0, NAN, "Sea state: data absent"],
		["fr", 1.2, 8.0, NAN, "État de la mer : données absentes"],
		["en", NAN, NAN, NAN, "Sea Hs n/a m, period n/a s, from n/a°"],
		["fr", NAN, NAN, NAN, "Mer Hs n/a m, période n/a s, de n/a°"],
		["en", 1.2, 8.0, 290.0, "Sea Hs 1.20 m, period 8.0 s, from 290°"],
		["fr", 1.2, 8.0, 290.0, "Mer Hs 1.20 m, période 8.0 s, de 290°"],
		["en", 1.2, 0.0, 290.0, "Sea state: data absent"],
		["fr", 1.2, 0.0, 290.0, "État de la mer : données absentes"],
		["en", 1.2, -1.0, 290.0, "Sea state: data absent"],
		["fr", 1.2, -1.0, 290.0, "État de la mer : données absentes"],
		["en", 1.2, INF, 290.0, "Sea state: data absent"],
		["fr", 1.2, INF, 290.0, "État de la mer : données absentes"],
		["en", 1.2, 0.5, 290.0, "Sea Hs 1.20 m, period 0.5 s, from 290°"],
		["fr", 1.2, 0.5, 290.0, "Mer Hs 1.20 m, période 0.5 s, de 290°"],
		["en", -1.0, 8.0, 290.0, "Sea state: data absent"],
		["fr", -1.0, 8.0, 290.0, "État de la mer : données absentes"],
		["en", INF, 8.0, 290.0, "Sea state: data absent"],
		["fr", INF, 8.0, 290.0, "État de la mer : données absentes"],
		["en", 0.0, 8.0, 290.0, "Sea Hs 0.00 m, period 8.0 s, from 290°"],
		["en", 1.2, 8.0, 370.0, "Sea Hs 1.20 m, period 8.0 s, from 10°"],
		["en", 1.2, 8.0, -10.0, "Sea Hs 1.20 m, period 8.0 s, from 350°"],
	]
	for row in hud:
		var got := SeaState.hud_line(str(row[0]), float(row[1]), float(row[2]), float(row[3]))
		var hud_ok := got == str(row[4])
		if not hud_ok:
			print("FAIL hud ", row[0], " got=[", got, "]")
		ok = ok and hud_ok
	if ok:
		print("sea HUD EN/FR OK")
	return ok

## Period <= 0, negative, or non-finite is absent and is not replaced by another period.
## A small positive period passes through. Finite directions wrap to [0, 360).
func _period_guard() -> bool:
	var ok := true
	# Input period, expected stored period. Finite inputs stay unchanged.
	# INF cannot be forwarded (it is not a period); the placeholder is 0, not a swell.
	var bad: Array = [
		[0.0, 0.0],
		[-1.0, -1.0],
		[INF, 0.0],
	]
	for row in bad:
		var per_in := float(row[0])
		var per_out := float(row[1])
		var r := SeaState.resolve(1.2, per_in, 290.0)
		var good := bool(r["absent"])
		good = good and is_equal_approx(float(r["hs"]), 0.0)
		good = good and is_equal_approx(float(r["per"]), per_out)
		good = good and is_equal_approx(float(r["dir"]), 290.0)
		good = good and not (is_finite(float(r["per"])) and float(r["per"]) > 0.0)
		print("sea bad period ", per_in, " -> absent=", r["absent"], " per=", r["per"], " ", "OK" if good else "FAIL")
		ok = ok and good
	var passed := SeaState.resolve(1.2, 0.5, 290.0)
	var pass_ok := not bool(passed["absent"])
	pass_ok = pass_ok and is_equal_approx(float(passed["hs"]), 1.2)
	pass_ok = pass_ok and is_equal_approx(float(passed["per"]), 0.5)
	pass_ok = pass_ok and is_equal_approx(float(passed["dir"]), 290.0)
	print("sea period 0.5 passthrough ", "OK" if pass_ok else "FAIL")
	ok = ok and pass_ok
	var neg_h := SeaState.resolve(-1.0, 8.0, 290.0)
	var neg_ok := bool(neg_h["absent"]) and is_equal_approx(float(neg_h["hs"]), 0.0) and is_equal_approx(float(neg_h["per"]), 8.0) and is_equal_approx(float(neg_h["dir"]), 290.0)
	print("sea negative height ", "OK" if neg_ok else "FAIL")
	ok = ok and neg_ok
	var inf_h := SeaState.resolve(INF, 8.0, 290.0)
	var inf_h_ok := bool(inf_h["absent"]) and is_equal_approx(float(inf_h["hs"]), 0.0) and is_equal_approx(float(inf_h["per"]), 8.0) and is_equal_approx(float(inf_h["dir"]), 290.0)
	print("sea infinite height ", "OK" if inf_h_ok else "FAIL")
	ok = ok and inf_h_ok
	var zero_h := SeaState.resolve(0.0, 8.0, 290.0)
	var zero_ok := not bool(zero_h["absent"]) and is_equal_approx(float(zero_h["hs"]), 0.0) and is_equal_approx(float(zero_h["per"]), 8.0) and is_equal_approx(float(zero_h["dir"]), 290.0)
	print("sea zero height kept ", "OK" if zero_ok else "FAIL")
	ok = ok and zero_ok
	var wraps: Array = [
		[370.0, 10.0],
		[-10.0, 350.0],
		[360.0, 0.0],
		[290.0, 290.0],
		[0.0, 0.0],
	]
	for w in wraps:
		var wrapped := SeaState.resolve(1.2, 8.0, float(w[0]))
		var w_ok := not bool(wrapped["absent"]) and is_equal_approx(float(wrapped["dir"]), float(w[1])) and is_equal_approx(float(wrapped["hs"]), 1.2) and is_equal_approx(float(wrapped["per"]), 8.0)
		if not w_ok:
			print("FAIL dir wrap ", w[0], " -> ", wrapped["dir"])
		ok = ok and w_ok
	var inf_d := SeaState.resolve(1.2, 8.0, INF)
	var inf_d_ok := bool(inf_d["absent"]) and is_equal_approx(float(inf_d["hs"]), 0.0) and is_equal_approx(float(inf_d["dir"]), 0.0) and is_equal_approx(float(inf_d["per"]), 8.0)
	if not inf_d_ok:
		print("FAIL non-finite direction ", inf_d)
	if ok and inf_d_ok:
		print("sea direction wrap OK")
	ok = ok and inf_d_ok
	return ok

## `forbidden` may appear in the result only when that same number was the input.
func _not_invented(out_v: float, in_v: float, forbidden: float) -> bool:
	if is_nan(out_v):
		return false
	if not is_equal_approx(out_v, forbidden):
		return true
	return (not is_nan(in_v)) and is_equal_approx(in_v, forbidden)

func _read_json(p: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		print("FAIL json ", p)
		return {}
	return parsed

func _provenance_ok(doc: Dictionary, label: String) -> bool:
	var why := WeatherStore.provenance_error(doc)
	if why != "":
		print("FAIL provenance ", label, ": ", why)
		return false
	print("provenance OK ", label)
	return true

func _gusts_ok(store: WeatherStore, label: String) -> bool:
	var ok := true
	for sample in store.data.get("samples", []):
		for hour in sample.get("hours", []):
			if hour.get("wind_speed_10m") == null or hour.get("wind_gusts_10m") == null:
				continue
			var w := float(hour["wind_speed_10m"])
			var g := float(hour["wind_gusts_10m"])
			if g < w:
				print("FAIL gust < wind in ", label, " t=", hour.get("t", hour.get("h")), " wind=", w, " gust=", g)
				ok = false
	if ok:
		print("gusts OK in ", label)
	return ok

func _xr_fallback() -> bool:
	# No headset runtime: xr_boot.gd must take the desktop path and log the line.
	var boot = load("res://scripts/xr_boot.gd").new()
	root.add_child(boot)
	var started: bool = boot.start()
	var saw := false
	for line in boot.logged_lines:
		if line == "bmsail-xr: fallback desktop":
			saw = true
	var good: bool = (not started) and bool(boot.fell_back) and saw
	if good:
		print("xr fallback OK")
	else:
		print("FAIL xr fallback started=", started, " fell_back=", boot.fell_back, " lines=", boot.logged_lines)
	return good

func _brand_guard() -> bool:
	# Canonical scan is tools/brand_guard.py (whole repo + optional APK).
	var root := ProjectSettings.globalize_path("res://").get_base_dir().get_base_dir()
	var script := root.path_join("tools/brand_guard.py")
	if not FileAccess.file_exists(script):
		print("FAIL brand-guard script missing: ", script)
		return false
	var out := []
	var code := OS.execute("python3", [script, "--root", root], out, true)
	for line in out:
		print(line)
	if code != 0:
		print("FAIL brand-guard exit ", code)
		return false
	return true
