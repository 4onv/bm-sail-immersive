class_name SailDatePicker
extends RefCounted
## PICO-31: catalogue of baked departure dates and the label shown for a requested date.
## The mode and the EN/FR label come from the baked file (mode, label_en, label_fr, coverage).
## No date is added when no baked file covers it. No weather value is invented.
## Godot already has a Control named DatePicker, so this class is SailDatePicker.

const NO_DATA_EN := "No data for this date"
const NO_DATA_FR := "Pas de données pour cette date"
const STALE_EN := "Forecast date has passed · shown as a replay"
const STALE_FR := "Date de prévision passée · affichée comme un rejeu"

var entries: Array[Dictionary] = []

func build(paths: Array[String] = []) -> void:
	entries.clear()
	var files: Array[String] = paths if not paths.is_empty() else WeatherStore.list_baked()
	for p in files:
		var store := WeatherStore.new()
		if not store.load_file(p):
			continue
		var dep := store.departure_date()
		if dep.length() < 10:
			continue
		var cov := str(store.data.get("coverage", ""))
		var span := coverage_span(cov, dep)
		entries.append({
			"path": p,
			"departure_date_utc": dep.substr(0, 10),
			"mode": store.mode(),
			"coverage": cov,
			"baked_utc": str(store.data.get("baked_utc", "")),
			"label_en": store.label("en"),
			"label_fr": store.label("fr"),
			"is_forecast": store.is_forecast(),
			"coverage_ok": bool(span["ok"]),
			"coverage_start": str(span["start"]),
			"coverage_end": str(span["end"]),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["departure_date_utc"]) < str(b["departure_date_utc"])
	)

## Date span of one coverage string. Unreadable coverage is not guessed.
static func coverage_span(coverage: String, departure: String) -> Dictionary:
	var none := {"ok": false, "start": "", "end": ""}
	var time_re := RegEx.new()
	time_re.compile("time (\\d{4}-\\d{2}-\\d{2})T\\d{2}:\\d{2}Z\\.\\.(\\d{4}-\\d{2}-\\d{2})T\\d{2}:\\d{2}Z")
	var m := time_re.search(coverage)
	if m:
		return {"ok": true, "start": m.get_string(1), "end": m.get_string(2)}
	var hour_re := RegEx.new()
	hour_re.compile("hour-index (\\d+)\\.\\.(\\d+) \\(departure (\\d{4}-\\d{2}-\\d{2})\\)")
	var h := hour_re.search(coverage)
	if h:
		var start := h.get_string(3)
		var last_hour := int(h.get_string(2))
		var end := add_days(start, int(last_hour / 24))
		if end == "":
			return none
		return {"ok": true, "start": start, "end": end}
	return none

static func add_days(iso_date: String, days: int) -> String:
	if iso_date.length() < 10:
		return ""
	var y := int(iso_date.substr(0, 4))
	var mo := int(iso_date.substr(5, 2))
	var d := int(iso_date.substr(8, 2))
	if y <= 0 or mo <= 0 or d <= 0:
		return ""
	var unix := Time.get_unix_time_from_datetime_dict({
		"year": y, "month": mo, "day": d, "hour": 12, "minute": 0, "second": 0
	})
	unix += days * 86400
	var dt := Time.get_datetime_dict_from_unix_time(unix)
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]

static func utc_today() -> String:
	return Time.get_datetime_string_from_system(true).substr(0, 10)

static func _date_ok(iso: String) -> bool:
	if iso.length() < 10:
		return false
	var re := RegEx.new()
	re.compile("^\\d{4}-\\d{2}-\\d{2}$")
	return re.search(iso.substr(0, 10)) != null

func index_of_path(path: String) -> int:
	for i in entries.size():
		if str(entries[i]["path"]) == path:
			return i
	return -1

func index_of_departure(date_utc: String) -> int:
	var day := date_utc.substr(0, 10)
	for i in entries.size():
		if str(entries[i]["departure_date_utc"]) == day:
			return i
	return -1

## Resolve a requested UTC date against the catalogue.
## clock_utc is YYYY-MM-DD. Empty clock uses the system UTC date.
func resolve(requested_date: String, clock_utc: String = "") -> Dictionary:
	var day := requested_date.substr(0, 10)
	var clock := clock_utc.substr(0, 10) if clock_utc != "" else utc_today()
	var blank := {
		"ok": false,
		"no_data": true,
		"stale_forecast": false,
		"path": "",
		"index": -1,
		"date": day,
		"mode": "",
		"label_en": NO_DATA_EN,
		"label_fr": NO_DATA_FR,
		"coverage_ok": false,
	}
	if not _date_ok(day):
		return blank
	var chosen := -1
	for i in entries.size():
		if str(entries[i]["departure_date_utc"]) == day:
			chosen = i
			break
	if chosen < 0:
		var hits: Array[int] = []
		for i in entries.size():
			var e: Dictionary = entries[i]
			if not bool(e["coverage_ok"]):
				continue
			var start := str(e["coverage_start"])
			var end := str(e["coverage_end"])
			if day >= start and day <= end:
				hits.append(i)
		if hits.size() == 1:
			chosen = hits[0]
		elif hits.size() > 1:
			# Overlapping coverages: do not guess which file. No data.
			return blank
	if chosen < 0:
		return blank
	var e: Dictionary = entries[chosen]
	var stale := str(e["mode"]) == "forecast" and str(e["departure_date_utc"]) < clock
	var label_en := str(e["label_en"])
	var label_fr := str(e["label_fr"])
	if stale:
		label_en = STALE_EN
		label_fr = STALE_FR
	if label_en.strip_edges() == "" or label_fr.strip_edges() == "":
		# File label missing: do not invent a mode name.
		if not stale:
			label_en = str(e["label_en"])
			label_fr = str(e["label_fr"])
	return {
		"ok": true,
		"no_data": false,
		"stale_forecast": stale,
		"path": str(e["path"]),
		"index": chosen,
		"date": day,
		"mode": str(e["mode"]),
		"label_en": label_en,
		"label_fr": label_fr,
		"coverage_ok": bool(e["coverage_ok"]),
		"departure_date_utc": str(e["departure_date_utc"]),
	}

func label_of(result: Dictionary, lang: String) -> String:
	return str(result.get("label_fr" if lang == "fr" else "label_en", NO_DATA_EN))

## World-locked list text. Only baked departure dates are listed.
func list_text(lang: String, selected_index: int, highlight_index: int, clock_utc: String = "") -> String:
	var fr := lang == "fr"
	var lines: PackedStringArray = []
	lines.append("Dates enregistrées" if fr else "Baked dates")
	for i in entries.size():
		var e: Dictionary = entries[i]
		var shown := resolve(str(e["departure_date_utc"]), clock_utc)
		var mark := ">" if i == highlight_index else " "
		var cur := "*" if i == selected_index else " "
		lines.append("%s%s %s  %s" % [mark, cur, str(e["departure_date_utc"]), label_of(shown, lang)])
	lines.append("[,] liste  ·  , . surligner  ·  Entrée choisir" if fr else "[,] list  ·  , . highlight  ·  Enter choose")
	return "\n".join(lines)
