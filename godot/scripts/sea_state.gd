class_name SeaState
extends RefCounted
## Pure sea-state decision for baked wave height, period and direction.
## A directional swell is drawn only when all three values are finite.
## Otherwise the sea is flat (hs = 0). A missing period or direction becomes 0,
## a neutral placeholder: it is not a guessed swell, and the boat is not animated.
## Finite numbers are returned unchanged, including when the other fields are
## missing (those numbers do not animate, because hs is 0).
##
## HUD: height known but period or direction missing -> a labelled absent state.
## Height itself missing keeps the existing n/a sea line (flat water, as before).

const ABSENT_EN := "Sea state: data absent"
const ABSENT_FR := "État de la mer : données absentes"

static func resolve(hs: float, per: float, dir: float) -> Dictionary:
	var height_missing := is_nan(hs)
	var period_missing := is_nan(per)
	var direction_missing := is_nan(dir)
	var absent := height_missing or period_missing or direction_missing
	return {
		"hs": 0.0 if absent else hs,
		"per": 0.0 if period_missing else per,
		"dir": 0.0 if direction_missing else dir,
		"absent": absent,
	}

## Sea line for the cockpit HUD. `lang` is "fr" or anything else (English).
static func hud_line(lang: String, hs: float, per: float, dir: float) -> String:
	var fr := lang == "fr"
	if not is_nan(hs) and (is_nan(per) or is_nan(dir)):
		return ABSENT_FR if fr else ABSENT_EN
	return _numeric_line(fr, hs, per, dir)

static func _fmt(v: float, d: int) -> String:
	return "n/a" if is_nan(v) else ("%." + str(d) + "f") % v

static func _numeric_line(fr: bool, hs: float, per: float, dir: float) -> String:
	if fr:
		return "Mer Hs %s m, période %s s, de %s°" % [_fmt(hs, 2), _fmt(per, 1), _fmt(dir, 0)]
	return "Sea Hs %s m, period %s s, from %s°" % [_fmt(hs, 2), _fmt(per, 1), _fmt(dir, 0)]
