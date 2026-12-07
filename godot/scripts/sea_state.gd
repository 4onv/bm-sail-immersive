class_name SeaState
extends RefCounted
## Pure sea-state decision for baked wave height, period and direction.
## A directional swell is drawn only when all three values are usable.
## Otherwise the sea is flat (rendered hs = 0). Nothing here invents a period,
## a height, or a direction.
##
## Height is usable when it is finite and >= 0. Zero is a real flat sea.
## A negative or non-finite height is missing.
## Period is usable when it is finite and > 0. A finite period is returned
## unchanged, including 0 and negatives: those are missing, not a cue to
## substitute another period. NaN and infinity become the neutral placeholder
## 0 (same as a missing sample in PICO-05). That placeholder is not a swell.
## Direction is wrapped to [0, 360) only when finite. Non-finite is missing
## and becomes the neutral placeholder 0.
##
## HUD: a usable height with a missing period or direction, or a negative or
## infinite height, uses the EN/FR absent label. A NaN height keeps the n/a line.

const ABSENT_EN := "Sea state: data absent"
const ABSENT_FR := "État de la mer : données absentes"

static func resolve(hs: float, per: float, dir: float) -> Dictionary:
	var height_missing := SeaState._height_missing(hs)
	var period_missing := SeaState._period_missing(per)
	var direction_missing := SeaState._direction_missing(dir)
	var absent := height_missing or period_missing or direction_missing
	return {
		"hs": 0.0 if absent else hs,
		# Finite periods stay as baked, even when they cannot drive a swell.
		# Only a non-finite period is cleared to the neutral placeholder.
		"per": 0.0 if not is_finite(per) else per,
		"dir": 0.0 if direction_missing else fposmod(dir, 360.0),
		"absent": absent,
	}

static func _height_missing(hs: float) -> bool:
	return not is_finite(hs) or hs < 0.0

static func _period_missing(per: float) -> bool:
	return not is_finite(per) or per <= 0.0

static func _direction_missing(dir: float) -> bool:
	return not is_finite(dir)

## Sea line for the cockpit HUD. `lang` is "fr" or anything else (English).
static func hud_line(lang: String, hs: float, per: float, dir: float) -> String:
	var fr := lang == "fr"
	if SeaState._absent_label(hs, per, dir):
		return ABSENT_FR if fr else ABSENT_EN
	var shown_dir := fposmod(dir, 360.0) if is_finite(dir) else dir
	return SeaState._numeric_line(fr, hs, per, shown_dir)

static func _absent_label(hs: float, per: float, dir: float) -> bool:
	# A negative or infinite height is not a printable sea state.
	if is_inf(hs) or (is_finite(hs) and hs < 0.0):
		return true
	# Height is known, but the period or the direction cannot be used.
	if is_finite(hs) and hs >= 0.0 and (SeaState._period_missing(per) or SeaState._direction_missing(dir)):
		return true
	return false

static func _fmt(v: float, d: int) -> String:
	return "n/a" if is_nan(v) else ("%." + str(d) + "f") % v

static func _numeric_line(fr: bool, hs: float, per: float, dir: float) -> String:
	if fr:
		return "Mer Hs %s m, période %s s, de %s°" % [SeaState._fmt(hs, 2), SeaState._fmt(per, 1), SeaState._fmt(dir, 0)]
	return "Sea Hs %s m, period %s s, from %s°" % [SeaState._fmt(hs, 2), SeaState._fmt(per, 1), SeaState._fmt(dir, 0)]
