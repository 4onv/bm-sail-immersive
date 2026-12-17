extends RefCounted
## Browse actual samples and frames; preserve the provider's missing values and climatology labels.
const FIELDS := [
	["wind_speed_10m", "Wind", "Vent", "kn"],
	["wind_gusts_10m", "Gust", "Rafale", "kn"],
	["wind_direction_10m", "Wind from", "Vent de", "°"],
	["wave_height", "Wave height", "Vagues", "m"],
	["wave_period", "Wave period", "Période", "s"],
	["swell_wave_height", "Swell", "Houle", "m"],
]
var station := 0
var hour := 0
var metric := 0
var source: Dictionary = {}

func reset(data: Dictionary, nm: float, seconds: float) -> void:
	source = data
	station = 0
	var nearest := INF
	var list := stations()
	for i in range(list.size()):
		var delta := absf(float(list[i].nm) - nm)
		if delta < nearest:
			station = i
			nearest = delta
	hour = clampi(roundi(seconds / 3600.0), 0, maxi(0, hours().size() - 1))

func stations() -> Array:
	return source.get("samples", [])

func hours() -> Array:
	var list := stations()
	if list.is_empty():
		return []
	return list[clampi(station, 0, list.size()-1)].get("hours", [])

func next_station(step: int) -> void:
	if not stations().is_empty():
		station = posmod(station + step, stations().size())
		hour = clampi(hour, 0, maxi(0, hours().size()-1))

func next_hour(step: int) -> void:
	if not hours().is_empty():
		hour = posmod(hour + step, hours().size())

func next_metric() -> void:
	metric = posmod(metric + 1, FIELDS.size())

func usable(value: Variant) -> bool:
	return (typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT) and is_finite(float(value))

func seek_peak() -> bool:
	var found := -1
	var peak := -INF
	var list := hours()
	for i in range(list.size()):
		var v: Variant = list[i].get(FIELDS[metric][0])
		if usable(v) and float(v) > peak:
			found = i
			peak = float(v)
	if found >= 0:
		hour = found
	return found >= 0

func next_missing() -> bool:
	var list := hours()
	for offset in range(1, list.size()+1):
		var index := posmod(hour + offset, list.size())
		if not usable(list[index].get(FIELDS[metric][0])):
			hour = index
			return true
	return false

func time_label(fr: bool) -> String:
	if hours().is_empty():
		return "n/a"
	var row: Dictionary = hours()[hour]
	if row.has("t"):
		return str(row.t)
	return ("Heure climatologique %02d" if fr else "Climatology hour %02d") % int(row.get("h", hour))

func distance() -> float:
	return float(stations()[station].nm) if not stations().is_empty() else NAN

func measurement(fr: bool) -> String:
	if hours().is_empty():
		return "n/a"
	var field: Array = FIELDS[metric]
	var raw: Variant = hours()[hour].get(field[0])
	var number := "%.1f" % float(raw) if usable(raw) else "n/a"
	return "%s  %s %s" % [field[2 if fr else 1], number, field[3]]

func spread(fr: bool) -> String:
	var available := 0
	var minimum := INF
	var maximum := -INF
	for row in hours():
		var v: Variant = row.get(FIELDS[metric][0])
		if usable(v):
			available += 1
			minimum = minf(minimum, float(v))
			maximum = maxf(maximum, float(v))
	if available == 0:
		return "n/a"
	return "%.1f–%.1f %s · %d/%d %s" % [minimum, maximum, FIELDS[metric][3], available, hours().size(), "présents" if fr else "available"]
