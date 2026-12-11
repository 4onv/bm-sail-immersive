extends RefCounted
## One sample per real second while sailing. A new departure begins a fresh instrument history.
const LIMIT := 120
const CHANNELS := [
	{"key":"speed","en":"Boat speed","fr":"Vitesse du bateau","unit":"kn","digits":1},
	{"key":"wind","en":"True wind","fr":"Vent vrai","unit":"kn","digits":1},
	{"key":"gust","en":"Gust","fr":"Rafale","unit":"kn","digits":1},
	{"key":"wave","en":"Wave height","fr":"Hauteur des vagues","unit":"m","digits":2},
	{"key":"period","en":"Wave period","fr":"Période des vagues","unit":"s","digits":1},
	{"key":"wind_angle","en":"Absolute wind angle","fr":"Angle absolu du vent","unit":"°","digits":1},
	{"key":"heel","en":"Estimated heel","fr":"Gîte estimée","unit":"°","digits":1},
	{"key":"leeway","en":"Estimated leeway","fr":"Dérive estimée","unit":"°","digits":1},
	{"key":"trim_error","en":"Manual trim error","fr":"Écart de réglage manuel","unit":"°","digits":1},
	{"key":"offset","en":"Course offset","fr":"Écart de cap","unit":"°","digits":1},
]
var channel := 0
var rows: Array[Dictionary] = []
var hold := 0.0
var real_elapsed := 0.0
var span := 30
var frozen: Array[Dictionary] = []
var pinned := false
var reference: Dictionary = {}
var index := 0

func reset() -> void:
	rows.clear()
	frozen.clear()
	reference.clear()
	hold = 0.0
	real_elapsed = 0.0
	index = 0
	pinned = false

func sample(dt: float, frame: Dictionary, voyage_s: float, nm: float) -> void:
	if dt <= 0 or not is_finite(dt):
		return
	real_elapsed += dt
	hold += dt
	if hold < 1.0 and not rows.is_empty():
		return
	hold = fmod(hold,1.0)
	var row := {"real": real_elapsed,"seconds":voyage_s,"nm":nm}
	for spec in CHANNELS:
		var value := number(frame, spec.key)
		row[spec.key] = value if is_finite(value) else null
	rows.append(row)
	if rows.size() > LIMIT:
		rows.pop_front()

func number(frame: Dictionary,key: String) -> float:
	match key:
		"wind_angle": return absf(float(frame.get("twa",NAN)))
		"trim_error": return absf(float(frame.get("target",NAN))-float(frame.get("sheet",NAN)))
		"offset": return wrapf(float(frame.get("heading",NAN))-float(frame.get("course",NAN)),-180,180)
		_: return float(frame.get(key,NAN))

func capture() -> void:
	frozen = rows.duplicate(true)
	index = maxi(0,frozen.size()-1)
	pinned = true

func next_channel(direction: int = 1) -> void:
	channel = posmod(channel + direction,CHANNELS.size())

func next_span() -> void:
	match span:
		15: span = 30
		30: span = 60
		60: span = 120
		_: span = 15

func window() -> Array[Dictionary]:
	var source := frozen if pinned else rows
	var out: Array[Dictionary] = []
	if source.is_empty():
		return out
	var cutoff := float(source.back().real) - span
	for row in source:
		if float(row.real) > cutoff:
			out.append(row)
	return out

func stats() -> Dictionary:
	var values := window()
	var sum := 0.0
	var low := INF
	var high := -INF
	var count := 0
	var minimum_index := -1
	var maximum_index := -1
	var key := str(CHANNELS[channel].key)
	for i in range(values.size()):
		var raw: Variant = values[i].get(key)
		if raw == null:
			continue
		var value := float(raw)
		if value < low:
			low = value
			minimum_index = i
		if value > high:
			high = value
			maximum_index = i
		sum += value
		count += 1
	return {"low":low if count else null,"high":high if count else null,
		"average":sum/count if count else null,"count":count,"total":values.size(),
		"low_index":minimum_index,"high_index":maximum_index}

func step(direction: int) -> void:
	var values := window()
	if not values.is_empty():
		index = posmod(clampi(index,0,values.size()-1) + direction,values.size())

func seek_extreme(high: bool) -> void:
	var bounds := stats()
	var found := int(bounds.high_index if high else bounds.low_index)
	if found >= 0:
		index = found

func current() -> Dictionary:
	var values := window()
	if values.is_empty(): return {}
	return values[clampi(index,0,values.size()-1)]

func set_reference() -> void:
	reference = current().duplicate(true)

func value_text(raw: Variant) -> String:
	if raw == null: return "n/a"
	var spec: Dictionary = CHANNELS[channel]
	return ("%."+str(spec.digits)+"f %s") % [float(raw),str(spec.unit)]

func sparkline() -> String:
	var values := window()
	if values.is_empty(): return "—"
	var bounds := stats()
	if int(bounds.count) == 0: return "n/a"
	var key := str(CHANNELS[channel].key)
	var bars := "▁▂▃▄▅▆▇█"
	var out := ""
	var buckets := mini(24,values.size())
	for b in range(buckets):
		var a := floori(float(b)*values.size()/buckets)
		var z := floori(float(b+1)*values.size()/buckets)
		var sum := 0.0
		var count := 0
		for i in range(a,z):
			var raw: Variant = values[i].get(key)
			if raw != null:
				sum += float(raw)
				count += 1
		if count == 0:
			out += "·"
		elif float(bounds.high) == float(bounds.low):
			out += bars[3]
		else:
			var fraction := (sum/count-float(bounds.low))/(float(bounds.high)-float(bounds.low))
			out += bars[clampi(roundi(fraction*7),0,7)]
	return out

func describe(fr: bool) -> PackedStringArray:
	var spec: Dictionary = CHANNELS[channel]
	var bounds := stats()
	var now := current()
	var key := str(spec.key)
	var out := PackedStringArray()
	out.append(str(spec.fr if fr else spec.en)+" · "+str(span)+" s")
	out.append(sparkline())
	out.append(("Échantillon" if fr else "Sample")+"  "+value_text(now.get(key)))
	out.append(("Moyenne" if fr else "Mean")+"  "+value_text(bounds.average))
	out.append("Min "+value_text(bounds.low)+"  Max "+value_text(bounds.high))
	out.append(("%d / %d mesures" if fr else "%d / %d readings") % [bounds.count,bounds.total])
	if reference.has(key) and reference[key] != null and now.get(key) != null:
		var delta := float(now[key])-float(reference[key])
		out.append(("Écart au repère" if fr else "Change from pin")+"  "+value_text(delta))
	return out
