class_name BoatPhysics
extends RefCounted
## Pure sailing estimate. No nodes and no scene tree. See docs/PHYSICS.md.
##
## This is a simulation, not a navigation aid. Missing inputs stay NaN.
## The polar table is the labelled estimate already loaded by Polar.
## Nothing here multiplies the wind. A missing wave height does not invent a sea.
##
## Basis labels, same style as data/polar/polar-estimate.json:
##   FIT      a published figure from docs/POLAR_SOURCES.md or boat_spec.gd
##   ASSUMED  not a measurement

## Fixed integration slice for the speed lag, in sim seconds. Not a measured boat time.
const SUBSTEP_S := 0.05
## Scales sim time and distance only. Visual motion does not use it.
## Default 1.0. The voyage clock (main.gd time_scale) is the step argument.
const SIM_TIME_SCALE := 1.0
## ASSUMED. No acceleration time is published in docs/POLAR_SOURCES.md
## or boat_spec.gd. First-order lag, then clamped to the polar sample.
## Sim seconds (PICO-41): it runs on the voyage clock, like distance.
const SPEED_LAG_S := 4.0
## ASSUMED. No wave-drag coefficient is published.
## Length in the formula is BoatSpec.LWL_M (13.42 m), which is published.
const WAVE_DRAG_K := 6.0
## ASSUMED clamp. No heel angle is published. Beam 7.35 m and
## displacement 17656 kg are published (boat_spec.gd); they are the
## reason the clamp stays small, not a measured heel.
const HEEL_PEAK_DEG := 5.0
## ASSUMED scale. 14 kn is the published sea-test wind at about 90° TWA
## (docs/POLAR_SOURCES.md). It is not a measured heel at that point.
const HEEL_TWS_REF_KN := 14.0
## ASSUMED clamp. No leeway angle is published.
const LEEWAY_PEAK_DEG := 6.0
## ASSUMED shape. Leeway falls to 0 at this TWA. 120° is a published
## speed-test angle (docs/POLAR_SOURCES.md), not a published leeway.
const LEEWAY_ZERO_TWA_DEG := 120.0
## ASSUMED. More leeway in lighter air, never above LEEWAY_PEAK_DEG.
const LEEWAY_TWS_REF_KN := 10.0
## ASSUMED denominator floor. Not a measured wind.
const LEEWAY_TWS_FLOOR_KN := 1.0

const WAVE_DRAG_NA_LINE := "bmsail: wave drag n/a"

var polar: Polar

static var wave_drag_na_count := 0
static var wave_drag_na_line := ""

## Scene start (PICO-41): the boat is at rest and accelerates through the lag.
static func start_state() -> Dictionary:
	return {"speed_kn": 0.0, "remain_s": 0.0}

static func reset_wave_drag_notice() -> void:
	wave_drag_na_count = 0
	wave_drag_na_line = ""

## EN/FR heel and leeway. Non-finite values print n/a. The words mark the estimate.
static func hud_motion_line(lang: String, heel_deg: float, leeway_deg: float) -> String:
	var heel := "n/a" if not is_finite(heel_deg) else "%.1f" % heel_deg
	var lee := "n/a" if not is_finite(leeway_deg) else "%.1f" % leeway_deg
	if lang == "fr":
		return "Gîte (ESTIMÉE) %s°  ·  Dérive (ESTIMÉE) %s°" % [heel, lee]
	return "Heel (ESTIMATED) %s°  ·  Leeway (ESTIMATED) %s°" % [heel, lee]

## state keys read and written: speed_kn, remain_s.
## Returns speed_kn, heel_deg, leeway_deg, polar_kn, wave_factor, tws_kn,
## sim_dt_s, distance_nm. tws_kn is the argument, unchanged.
## dt_s is real seconds; time_scale is the voyage clock (main.gd, default 1
## here). The lag, sim_dt_s and distance_nm all use
## sim_dt = dt_s * SIM_TIME_SCALE * time_scale.
func step(state: Dictionary, twa_deg: float, tws_kn: float, hs_m: float, dt_s: float, time_scale := 1.0) -> Dictionary:
	var sim_dt := 0.0
	if is_finite(dt_s) and dt_s > 0.0 and is_finite(time_scale) and time_scale > 0.0:
		sim_dt = dt_s * SIM_TIME_SCALE * time_scale
	var wind_ok := is_finite(twa_deg) and is_finite(tws_kn) and tws_kn >= 0.0
	var polar_kn := NAN
	if wind_ok:
		polar_kn = NAN if polar == null else polar.speed(twa_deg, tws_kn)
	var wave := _wave_factor(hs_m)
	var target := NAN
	if is_finite(polar_kn):
		target = polar_kn * wave
		if target > polar_kn:
			target = polar_kn
	var heel := NAN
	var leeway := NAN
	if wind_ok:
		heel = _heel_deg(twa_deg, tws_kn)
		leeway = _leeway_deg(twa_deg, tws_kn)
	var speed := _state_speed(state)
	var remain := _state_remain(state)
	if not is_finite(target):
		speed = NAN
		remain = 0.0
	else:
		if not is_finite(speed):
			speed = _cap_to_polar(target, polar_kn)
		if sim_dt > 0.0:
			var left := remain + sim_dt
			var n := int(floor(left / SUBSTEP_S))
			if n >= 1:
				# First slice caps a speed above the polar. After it the speed is
				# between 0 and polar_kn, so the remaining n - 1 slices are one
				# exact exponential step (no loop, any voyage time scale).
				speed = _approach(speed, target, polar_kn, SUBSTEP_S)
				if n > 1:
					speed = _approach(speed, target, polar_kn, float(n - 1) * SUBSTEP_S)
				left -= float(n) * SUBSTEP_S
			remain = maxf(left, 0.0)
	state["speed_kn"] = speed
	state["remain_s"] = remain
	var distance := 0.0
	if sim_dt > 0.0 and is_finite(speed):
		distance = speed * sim_dt / 3600.0
	return {
		"speed_kn": speed,
		"heel_deg": heel,
		"leeway_deg": leeway,
		"polar_kn": polar_kn,
		"wave_factor": wave,
		"tws_kn": tws_kn,
		"sim_dt_s": sim_dt,
		"distance_nm": distance,
	}

func _state_speed(state: Dictionary) -> float:
	if not state.has("speed_kn"):
		return NAN
	return float(state["speed_kn"])

func _state_remain(state: Dictionary) -> float:
	if not state.has("remain_s"):
		return 0.0
	var remain := float(state["remain_s"])
	if not is_finite(remain) or remain < 0.0:
		return 0.0
	return remain

## factor = 1 / (1 + WAVE_DRAG_K * (hs / LWL)^2). Never above 1.
## Missing or negative hs: 1.0, and one `bmsail: wave drag n/a` log.
func _wave_factor(hs_m: float) -> float:
	if not is_finite(hs_m) or hs_m < 0.0:
		_note_wave_na()
		return 1.0
	var lwl := BoatSpec.LWL_M
	if not is_finite(lwl) or lwl <= 0.0:
		_note_wave_na()
		return 1.0
	var ratio := hs_m / lwl
	var factor := 1.0 / (1.0 + WAVE_DRAG_K * ratio * ratio)
	if not is_finite(factor) or factor > 1.0:
		return 1.0
	if factor < 0.0:
		return 0.0
	return factor

func _note_wave_na() -> void:
	if wave_drag_na_count > 0:
		return
	wave_drag_na_line = WAVE_DRAG_NA_LINE
	wave_drag_na_count = 1
	print(wave_drag_na_line)

## Positive heel_deg lifts local +X (starboard), which is heel to port.
## Wind from starboard (TWA > 0) returns a positive angle.
func _heel_deg(twa_deg: float, tws_kn: float) -> float:
	var signed := _signed_twa(twa_deg)
	var shape := sin(deg_to_rad(absf(signed)))
	if shape < 0.0:
		shape = 0.0
	var wind := 0.0
	if HEEL_TWS_REF_KN > 0.0 and tws_kn > 0.0:
		wind = tws_kn / HEEL_TWS_REF_KN
		wind = wind * wind
		if wind > 1.0:
			wind = 1.0
	var mag := HEEL_PEAK_DEG * shape * wind
	if mag > HEEL_PEAK_DEG:
		mag = HEEL_PEAK_DEG
	if mag < 0.0:
		mag = 0.0
	if signed > 0.0:
		return mag
	if signed < 0.0:
		return -mag
	return 0.0

## Positive leeway is added to the heading to make the track.
## Wind from starboard (TWA > 0) returns a negative angle (track to port).
func _leeway_deg(twa_deg: float, tws_kn: float) -> float:
	var signed := _signed_twa(twa_deg)
	var shape := 0.0
	if LEEWAY_ZERO_TWA_DEG > 0.0:
		shape = (LEEWAY_ZERO_TWA_DEG - absf(signed)) / LEEWAY_ZERO_TWA_DEG
		if shape < 0.0:
			shape = 0.0
		if shape > 1.0:
			shape = 1.0
	var denom := tws_kn
	if denom < LEEWAY_TWS_FLOOR_KN:
		denom = LEEWAY_TWS_FLOOR_KN
	var wind := 0.0
	if denom > 0.0:
		wind = LEEWAY_TWS_REF_KN / denom
	if wind > 1.0:
		wind = 1.0
	if wind < 0.0:
		wind = 0.0
	var mag := LEEWAY_PEAK_DEG * shape * wind
	if mag > LEEWAY_PEAK_DEG:
		mag = LEEWAY_PEAK_DEG
	if mag < 0.0:
		mag = 0.0
	if signed > 0.0:
		return -mag
	if signed < 0.0:
		return mag
	return 0.0

func _signed_twa(twa_deg: float) -> float:
	return fposmod(twa_deg + 180.0, 360.0) - 180.0

func _approach(speed: float, target: float, polar_kn: float, h: float) -> float:
	var next := target
	if is_finite(speed) and SPEED_LAG_S > 0.0:
		next = target + (speed - target) * exp(-h / SPEED_LAG_S)
	return _cap_to_polar(next, polar_kn)

## Numerical floor at 0: the estimated polar has no negative speeds.
func _cap_to_polar(speed: float, polar_kn: float) -> float:
	var out := speed
	if is_finite(polar_kn) and out > polar_kn:
		out = polar_kn
	if out < 0.0:
		out = 0.0
	return out
