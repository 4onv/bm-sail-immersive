class_name WeatherStore
extends RefCounted
## Loads a baked weather file (tools/bake_weather.py) and answers
## "wind / sea at nautical-mile X, hour H of the window". Never invents:
## a missing value comes back as NAN and the HUD prints "n/a".
## Schema bm-sail-weather/1 (flat res://data/weather-*.json) and
## bm-sail-weather/2 (res://data/<leg-id>/weather-*.json) both load.

var data: Dictionary = {}
var path: String = ""

## Five provenance keys required on every baked file (tools/data_guard.py).
const PROVENANCE_KEYS: Array[String] = ["source", "licence", "retrieved_at", "mode", "coverage"]
const SCHEMAS: Array[String] = ["bm-sail-weather/1", "bm-sail-weather/2"]

static func list_baked(dir_path: String = "res://data") -> Array[String]:
	var out: Array[String] = []
	_collect_weather(dir_path, out, 0)
	out.sort()
	return out

static func _collect_weather(dir_path: String, out: Array[String], depth: int) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for f in d.get_files():
		if f.begins_with("weather-") and f.ends_with(".json"):
			out.append(dir_path.path_join(f))
	# v2 layout is one directory under res://data: <leg-id>/weather-*.json
	if depth >= 1:
		return
	for sub in d.get_directories():
		if sub.begins_with("."):
			continue
		_collect_weather(dir_path.path_join(sub), out, depth + 1)

static func provenance_error(doc: Dictionary) -> String:
	for k in PROVENANCE_KEYS:
		if not doc.has(k):
			return "missing " + k
		if typeof(doc[k]) != TYPE_STRING or str(doc[k]).strip_edges().is_empty():
			return "empty or non-string " + k
	if not _iso8601_utc(str(doc["retrieved_at"])):
		return "retrieved_at is not ISO-8601 UTC"
	return ""

static func _iso8601_utc(ts: String) -> bool:
	var re := RegEx.new()
	re.compile("^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}(:\\d{2})?(Z|\\+00:00)$")
	return re.search(ts) != null

func load_file(p: String) -> bool:
	path = p
	var txt := FileAccess.get_file_as_string(p)
	if txt.is_empty():
		return false
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	data = parsed
	var schema := str(data.get("schema", ""))
	if not SCHEMAS.has(schema):
		push_error("schema: unsupported " + schema + " in " + p)
		return false
	var why := provenance_error(data)
	if why != "":
		push_error("provenance: " + why + " in " + p)
		return false
	return true

func mode() -> String: return data.get("mode", "")
func is_forecast() -> bool: return bool(data.get("is_forecast", false))
func departure_date() -> String: return data.get("departure_date_utc", "")
func label(lang: String) -> String: return data.get("label_" + lang, "")
func attribution() -> String: return data.get("attribution", "")

func _num(v) -> float:
	return NAN if v == null else float(v)

## Linear interpolation between the sample points along the leg (by nm), nearest hour.
func at(nm: float, hour: float, key: String) -> float:
	var samples: Array = data.get("samples", [])
	if samples.is_empty():
		return NAN
	var lo = samples[0]
	var hi = samples[samples.size() - 1]
	for i in range(samples.size() - 1):
		if nm >= samples[i]["nm"] and nm <= samples[i + 1]["nm"]:
			lo = samples[i]; hi = samples[i + 1]; break
	var h := clampi(int(round(hour)), 0, lo["hours"].size() - 1)
	var a := _num(lo["hours"][h].get(key))
	var b := _num(hi["hours"][h].get(key))
	if is_nan(a) or is_nan(b):
		return NAN
	var span: float = float(hi["nm"]) - float(lo["nm"])
	var t: float = 0.0 if span <= 0.0 else clampf((nm - float(lo["nm"])) / span, 0.0, 1.0)
	if key.ends_with("direction") or key.ends_with("direction_10m"):
		return fposmod(rad_to_deg(lerp_angle(deg_to_rad(a), deg_to_rad(b), t)), 360.0)
	return lerpf(a, b, t)
