extends RefCounted
## Search consecutive frames in the selected departure. Each preset carries its measurement unit.
const PRESETS := [
	{"id":"wind10", "metric":"wind_speed_10m", "min":10.0, "max":INF, "en":"Wind at least 10 kn", "fr":"Vent d’au moins 10 kn"},
	{"id":"light", "metric":"wind_speed_10m", "min":0.0, "max":6.0, "en":"Wind up to 6 kn", "fr":"Vent de 6 kn ou moins"},
	{"id":"medium", "metric":"wind_speed_10m", "min":6.0, "max":12.0, "en":"Wind 6–12 kn", "fr":"Vent de 6 à 12 kn"},
	{"id":"gust", "metric":"wind_gusts_10m", "min":15.0, "max":INF, "en":"Gusts at least 15 kn", "fr":"Rafales d’au moins 15 kn"},
	{"id":"swell", "metric":"swell_wave_height", "min":0.5, "max":INF, "en":"Swell at least 0.5 m", "fr":"Houle d’au moins 0,5 m"},
	{"id":"small_wave", "metric":"wave_height", "min":0.0, "max":1.0, "en":"Waves up to 1 m", "fr":"Vagues de 1 m ou moins"},
	{"id":"wave", "metric":"wave_height", "min":1.0, "max":2.5, "en":"Waves 1–2.5 m", "fr":"Vagues de 1 à 2,5 m"},
	{"id":"long", "metric":"wave_period", "min":8.0, "max":INF, "en":"Period at least 8 s", "fr":"Période d’au moins 8 s"},
]
const DURATIONS := [1, 3, 6, 12]
var preset := 0
var duration := 1
var index := 0
var clips: Array[Dictionary] = []
var data: Dictionary = {}
var station := -1

func reset(bake: Dictionary) -> void:
	data = bake
	station = -1
	scan()

func cycle_preset(step: int) -> void:
	preset = posmod(preset+step,PRESETS.size())
	scan()

func cycle_duration() -> void:
	duration = posmod(duration+1,DURATIONS.size())
	scan()

func cycle_station() -> void:
	var samples: Array = data.get("samples",[])
	if samples.is_empty(): return
	station += 1
	if station >= samples.size(): station = -1
	scan()

func station_label(fr: bool) -> String:
	if station < 0:
		return "Tous les points" if fr else "All samples"
	return "%.1f nm" % float(data.samples[station].nm)

func inside(raw: Variant, spec: Dictionary) -> bool:
	if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
		return false
	var v := float(raw)
	return is_finite(v) and v >= float(spec.min) and v <= float(spec.max)

func scan() -> void:
	clips.clear()
	index = 0
	var samples: Array = data.get("samples",[])
	var spec: Dictionary = PRESETS[preset]
	for s in range(samples.size()):
		if station >= 0 and station != s: continue
		var sample: Dictionary = samples[s]
		var frames: Array = sample.get("hours",[])
		var start := -1
		var minimum := INF
		var maximum := -INF
		for i in range(frames.size()+1):
			var raw: Variant = frames[i].get(spec.metric) if i<frames.size() else null
			if inside(raw,spec):
				if start < 0: start = i
				minimum = minf(minimum,float(raw))
				maximum = maxf(maximum,float(raw))
				continue
			if start >= 0 and i-start >= int(DURATIONS[duration]):
				clips.append({"station":s,"nm":sample.nm,"start":start,"length":i-start,
					"first":frames[start],"last":frames[i-1],"min":minimum,"max":maximum})
			start = -1
			minimum = INF
			maximum = -INF

func next(step: int) -> void:
	if not clips.is_empty(): index = posmod(index+step,clips.size())

func current() -> Dictionary:
	return {} if clips.is_empty() else clips[index]

func stamp(row: Dictionary,fr: bool) -> String:
	if row.has("t"):
		return str(row.t)
	return ("Heure climatologique %02d" if fr else "Climatology hour %02d") % int(row.get("h",0))

func describe(fr: bool) -> PackedStringArray:
	var out := PackedStringArray()
	out.append(str(data.get("label_fr" if fr else "label_en","n/a")))
	out.append(str(PRESETS[preset]["fr" if fr else "en"]) + " · " + station_label(fr))
	out.append(("Durée minimale : %d h" if fr else "Minimum duration: %d h") % int(DURATIONS[duration]))
	if clips.is_empty():
		out.append("Aucun passage correspondant" if fr else "No matching clip")
		return out
	var clip := current()
	out.append("%d/%d · %.1f nm · %d h" % [index+1,clips.size(),clip.nm,clip.length])
	out.append(stamp(clip.first,fr)+" → "+stamp(clip.last,fr))
	var units: Dictionary = data.get("units",{})
	out.append("Min %.1f · Max %.1f %s" % [clip.min,clip.max,units.get(PRESETS[preset].metric,"")])
	return out
