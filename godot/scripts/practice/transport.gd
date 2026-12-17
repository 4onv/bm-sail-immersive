extends RefCounted
## Holds rehearsal bounds in voyage seconds. A passage can stop or loop at its last sampled hour.
const SPEEDS := [1.0, 30.0, 120.0, 600.0, 1800.0, 3600.0]
var configured := false
var playing := false
var looped := false
var completed := 0
var file := ""
var title := ""
var start_seconds := 0.0
var end_seconds := 0.0
var start_nm := 0.0
var last_cause := ""
var speed_index := 2
# Only an active rehearsal can move this clock. Free sail can be hours ahead
# of a newly selected clip, or on a different departure altogether.
var cursor := 0.0
var resume_nm := 0.0

func can_resume(path: String) -> bool:
	return configured and not playing and last_cause == "user" and path == file and cursor < end_seconds

func remember(seconds: float, nm: float) -> void:
	if playing and is_finite(seconds) and is_finite(nm):
		cursor = clampf(seconds, start_seconds, end_seconds)
		resume_nm = maxf(0.0, nm)

func set_clip(path: String, label: String, nm: float, first: int, length: int, available: int) -> bool:
	if path.is_empty() or not is_finite(nm) or nm < 0:
		return false
	if first < 0 or length < 1 or available < 1 or first >= available:
		return false
	file = path
	title = label
	start_nm = nm
	start_seconds = first * 3600.0
	cursor = start_seconds
	resume_nm = nm
	# WeatherStore selects the nearest hour; stop at the boundary before the next frame.
	end_seconds = minf((first+length-0.5)*3600.0,available*3600.0)
	configured = end_seconds > start_seconds
	playing = false
	completed = 0
	last_cause = ""
	return configured

func set_live_speed(value: float) -> void:
	var nearest := INF
	for i in range(SPEEDS.size()):
		var d := absf(float(SPEEDS[i])-value)
		if d < nearest:
			nearest = d
			speed_index = i

func next_speed(direction: int) -> float:
	speed_index = posmod(speed_index+direction,SPEEDS.size())
	return float(SPEEDS[speed_index])

func begin(path: String) -> bool:
	if not configured or file != path: return false
	playing = true
	last_cause = ""
	return true

func stop(cause: String) -> void:
	playing = false
	last_cause = cause

func clear() -> void:
	configured = false
	playing = false
	file = ""
	last_cause = ""

func evaluate(path: String, seconds: float, nm: float, leg_length: float) -> String:
	if not playing:
		return ""
	if path != file:
		stop("departure")
		return "departure"
	if seconds < start_seconds-1 or not is_finite(seconds):
		stop("seek")
		return "seek"
	remember(seconds, nm)
	if seconds < end_seconds and nm < leg_length:
		return ""
	completed += 1
	last_cause = "leg" if nm >= leg_length else "time"
	if looped: return "loop"
	playing = false
	return "finish"

func fraction(seconds: float) -> float:
	if not configured or end_seconds <= start_seconds: return 0.0
	return clampf((seconds-start_seconds)/(end_seconds-start_seconds),0.0,1.0)

func clock(seconds: float) -> String:
	var t := maxi(0,int(seconds))
	return "%02d:%02d:%02d" % [int(t/3600),int(t/60)%60,t%60]

func summary(fr: bool) -> PackedStringArray:
	var out := PackedStringArray()
	if not configured:
		out.append("Sélectionnez un passage météo." if fr else "Select a weather clip.")
		return out
	out.append(title)
	out.append("%.1f nm · %s → %s" % [start_nm,clock(start_seconds),clock(end_seconds)])
	out.append(("Progression : %.0f %%" if fr else "Progress: %.0f %%") % (fraction(cursor)*100))
	out.append(("Lectures terminées : %d" if fr else "Completed passes: %d") % completed)
	if last_cause == "user":
		out.append(("Arrêt à " if fr else "Stopped at ") + clock(cursor))
	elif last_cause=="leg":
		out.append("Fin du tronçon atteinte" if fr else "Reached the end of the leg")
	elif last_cause=="time":
		out.append("Fin du passage atteinte" if fr else "Reached the end of the clip")
	return out
