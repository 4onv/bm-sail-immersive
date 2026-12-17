extends RefCounted
## Tracks real, unpaused practice time. The voyage speed multiplier only affects the voyage clock.
var exercise: Dictionary = {}
var active := false
var elapsed := 0.0
var valid := 0.0
var in_band := 0.0
var streak := 0.0
var best_streak := 0.0
var best_error := INF
var samples := 0
var weighted_sum := 0.0
var low := INF
var high := -INF
var latest := NAN
var trace: Array[Dictionary] = []
var next_point := 0.0
var baseline_heading := NAN
var outcome := ""
var origin: Dictionary = {}

func begin(spec: Dictionary, context: Dictionary) -> void:
	exercise = spec.duplicate(true)
	origin = context.duplicate(true)
	active = true
	elapsed = 0.0
	valid = 0.0
	in_band = 0.0
	streak = 0.0
	best_streak = 0.0
	best_error = INF
	samples = 0
	weighted_sum = 0.0
	low = INF
	high = -INF
	latest = NAN
	next_point = 0.0
	trace.clear()
	baseline_heading = float(context.get("heading", NAN))
	outcome = ""

func value_for(frame: Dictionary) -> float:
	var metric := str(exercise.get("metric", ""))
	match metric:
		"course_signed":
			return wrapf(float(frame.get("heading", NAN)) - float(frame.get("course", NAN)), -180.0, 180.0)
		"sheet_delta":
			return float(frame.get("sheet", NAN)) - float(frame.get("target", NAN))
		"heading_change":
			var heading := float(frame.get("heading", NAN))
			if not is_finite(baseline_heading) and is_finite(heading):
				baseline_heading = heading
			return wrapf(heading - baseline_heading, -180.0, 180.0)
		"trim_error":
			var target := float(frame.get("target", NAN))
			var sheet := float(frame.get("sheet", NAN))
			return absf(sheet - target)
		"course_error":
			return absf(wrapf(float(frame.get("heading", NAN)) - float(frame.get("course", NAN)), -180.0, 180.0))
		"wind_angle":
			return absf(float(frame.get("twa", NAN)))
		_:
			return float(frame.get(metric, NAN))

func tick(dt: float, frame: Dictionary) -> String:
	if not active or dt <= 0.0 or not is_finite(dt):
		return ""
	var remaining := maxf(0.0, float(exercise.timeout) - elapsed)
	var step := minf(dt, remaining)
	elapsed += step
	latest = value_for(frame)
	if is_finite(latest):
		valid += step
		samples += 1
		weighted_sum += latest * step
		low = minf(low, latest)
		high = maxf(high, latest)
		var error := maxf(maxf(float(exercise.low) - latest, latest - float(exercise.high)), 0.0)
		best_error = minf(best_error, error)
		if error <= 0.0:
			in_band += step
			streak += step
			best_streak = maxf(best_streak, streak)
		else:
			streak = 0.0
	else:
		streak = 0.0
	if elapsed >= next_point:
		trace.append({"s": elapsed, "v": latest if is_finite(latest) else null, "hold": streak})
		next_point = elapsed + 1.0
	if streak + 0.00001 >= float(exercise.hold):
		return finish("complete")
	if elapsed >= float(exercise.timeout):
		return finish("expired" if valid > 0 else "unavailable")
	return ""

func finish(reason: String) -> String:
	if not active:
		return ""
	active = false
	outcome = reason
	return reason

func result() -> Dictionary:
	return {
		"id": exercise.get("id", ""),
		"outcome": outcome,
		"elapsed": elapsed,
		"valid": valid,
		"in_band": in_band,
		"best_hold": best_streak,
		"mean": weighted_sum / valid if valid > 0 else null,
		"min": low if is_finite(low) else null,
		"max": high if is_finite(high) else null,
		"origin": origin.duplicate(true),
		"trace": trace.duplicate(true),
	}
