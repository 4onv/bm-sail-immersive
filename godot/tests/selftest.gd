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
	print("SELFTEST ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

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
