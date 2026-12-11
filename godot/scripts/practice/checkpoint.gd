extends RefCounted
## Optional cockpit controls travel with newly saved positions. Earlier bookmarks remain readable.
const FIELDS := [
	["wind", "True wind", "Vent vrai", "kn"],
	["gust", "Gust", "Rafale", "kn"],
	["wave", "Wave height", "Hauteur des vagues", "m"],
	["period", "Wave period", "Période des vagues", "s"],
	["speed", "Boat speed", "Vitesse du bateau", "kn"],
	["heel", "Estimated heel", "Gîte estimée", "°"],
	["leeway", "Estimated leeway", "Dérive estimée", "°"],
]

static func clean(value: Variant) -> Variant:
	if (typeof(value)==TYPE_FLOAT or typeof(value)==TYPE_INT) and is_finite(float(value)):
		return float(value)
	return null

static func capture(host, point: Dictionary, frame: Dictionary) -> Dictionary:
	var full := point.duplicate(true)
	full["version"] = 2
	full["time_scale"] = host.time_scale
	full["helm"] = {
		"autopilot":host.helm.autopilot,
		"centring":host.helm.centring,
		"offset":clean(host.helm.offset_deg),
		"heading":clean(host.helm.heading_deg),
		"sheet":clean(host.helm.sheet_deg),
	}
	full["physics"] = {
		"speed_kn":clean(host.phys_state.get("speed_kn")),
		"remain_s":clean(host.phys_state.get("remain_s")),
	}
	var readings := {}
	for field in FIELDS:
		readings[field[0]] = clean(frame.get(field[0]))
	full["readings"] = readings
	return full

static func restore(host, point: Dictionary) -> void:
	if int(point.get("version",1)) != 2:
		return
	var controls: Dictionary = point.get("helm",{})
	host.helm.autopilot = bool(controls.get("autopilot",true))
	host.helm.centring = bool(controls.get("centring",false))
	var offset: Variant = clean(controls.get("offset"))
	if offset != null:
		host.helm.offset_deg = clampf(offset,-HelmInput.HELM_MAX_OFFSET_DEG,HelmInput.HELM_MAX_OFFSET_DEG)
	var heading: Variant = clean(controls.get("heading"))
	if heading != null:
		host.helm.heading_deg = fposmod(heading,360)
		host._heading = host.helm.heading_deg
	var sheet: Variant = clean(controls.get("sheet"))
	host.helm.sheet_deg = NAN if sheet == null else clampf(sheet,HelmInput.SHEET_MIN_DEG,HelmInput.SHEET_MAX_DEG)
	var scale: Variant = clean(point.get("time_scale"))
	if scale != null: host.time_scale = clampf(scale,1,3600)
	var state: Dictionary = point.get("physics",{})
	var speed: Variant = clean(state.get("speed_kn"))
	if speed != null:
		host.phys_state["speed_kn"] = maxf(0,speed)
	var remainder: Variant = clean(state.get("remain_s"))
	if remainder != null:
		host.phys_state["remain_s"] = maxf(0,remainder)

static func compare(point: Dictionary, frame: Dictionary, fr: bool) -> PackedStringArray:
	var out := PackedStringArray()
	var saved: Dictionary = point.get("readings",{})
	if saved.is_empty():
		out.append("Aucun instrument enregistré à ce point" if fr else "No instrument readings saved at this point")
		return out
	out.append("Point enregistré → position actuelle" if fr else "Saved point → current position")
	for field in FIELDS:
		var key := str(field[0])
		var a: Variant = clean(saved.get(key))
		var b: Variant = clean(frame.get(key))
		var left := "n/a" if a==null else "%.1f" % float(a)
		var right := "n/a" if b==null else "%.1f" % float(b)
		out.append("%s   %s → %s %s" % [field[2 if fr else 1],left,right,field[3]])
	return out
