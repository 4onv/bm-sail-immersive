class_name HelmInput
extends RefCounted
## Helm and sheet state for PICO-41. Pure state and mapping: no nodes, no
## scene tree, no physics. See docs/CONTROLS.md.
##
## Desktop keys and gamepad are the six InputMap actions in project.godot.
## XR controllers are read by main.gd from the existing OpenXR action map
## (`primary` thumbstick, `trigger`, `primary_click`) and passed in as the
## same -1..1 axes. Hand and eye input are not supported in v1.
##
## Time here is real (wall) seconds: these values are about view comfort,
## not about the boat. The voyage clock is not used.
##
## Basis labels, same style as boat_physics.gd:
##   ASSUMED  not a measurement; a comfort or display choice

const ACTIONS: Array[String] = [
	"helm_left", "helm_right", "sheet_in", "sheet_out", "helm_centre", "toggle_autopilot",
]

## ASSUMED comfort value. Offset change per second at full helm input.
## No helm or rudder rate is published for this generic boat.
const HELM_RATE_DEG_S := 10.0
## ASSUMED clamp. Largest manual offset from the leg course, either side.
## A display and gameplay limit, not a boat figure.
const HELM_MAX_OFFSET_DEG := 60.0
## ASSUMED comfort value. Return rate for helm_centre and for the autopilot
## rejoining the course.
const CENTRE_RATE_DEG_S := 6.0
## ASSUMED comfort cap. Largest yaw rate of the boat node, and so of the
## seated view that rides on it. Course changes at leg points use it too.
## Not a measured turning rate.
const YAW_RATE_MAX_DEG_S := 6.0
## ASSUMED. Boom angle change per second at full sheet input.
const SHEET_RATE_DEG_S := 15.0
## Boom range: the clamp already used by Boat.trim_target_deg (8° to 88°).
const SHEET_MIN_DEG := 8.0
const SHEET_MAX_DEG := 88.0
## ASSUMED display tolerance for « réglée » / "trimmed". Display only:
## it does not change speed (docs/PHYSICS.md, Sheet trim).
const TRIM_TOLERANCE_DEG := 5.0
## ASSUMED. Analog deadzone for the XR thumbstick X and triggers, the same
## value as the InputMap deadzone in project.godot.
const XR_DEADZONE := 0.2

const TRIM_NA := "n/a"
const TRIM_OVER := "over"
const TRIM_EASED := "eased"
const TRIM_OK := "trimmed"

var autopilot := true
## Manual offset from the leg course. + is to starboard (heading grows).
var offset_deg := 0.0
var centring := false
## Smoothed heading of the boat node. NaN until the first course is known.
var heading_deg := NAN
## User boom angle. NaN means automatic: the boom follows the trim target.
var sheet_deg := NAN

func reset() -> void:
	autopilot = true
	offset_deg = 0.0
	centring = false
	heading_deg = NAN
	sheet_deg = NAN

func toggle_autopilot() -> void:
	autopilot = not autopilot
	centring = false

func centre() -> void:
	centring = true

## Desktop and gamepad axes from the InputMap. Negative helm is to port,
## positive sheet is sheet in (boom towards the centreline).
static func read_actions() -> Vector2:
	var helm := Input.get_axis("helm_left", "helm_right")
	var sheet := Input.get_axis("sheet_out", "sheet_in")
	return Vector2(helm, sheet)

## Keeps the stronger of two axes, after the XR deadzone on the XR one.
static func merge_axis(a: float, xr: float) -> float:
	var x := xr if is_finite(xr) else 0.0
	if absf(x) < XR_DEADZONE:
		x = 0.0
	var y := a if is_finite(a) else 0.0
	var out := y if absf(y) >= absf(x) else x
	return clampf(out, -1.0, 1.0)

## + = wind from starboard. NaN in, NaN out.
static func twa_deg(wind_from_deg: float, heading: float) -> float:
	if not is_finite(wind_from_deg) or not is_finite(heading):
		return NAN
	return fposmod(wind_from_deg - heading + 180.0, 360.0) - 180.0

## Moves the offset and the smoothed heading. Returns the helmed heading,
## or NaN when the course is unknown and no heading exists yet.
func update_helm(course_deg: float, helm_axis: float, dt_s: float) -> float:
	var dt := dt_s if is_finite(dt_s) and dt_s > 0.0 else 0.0
	var axis := clampf(helm_axis, -1.0, 1.0) if is_finite(helm_axis) else 0.0
	if axis != 0.0:
		# Helm input takes the helm from the autopilot.
		autopilot = false
		centring = false
		offset_deg = clampf(offset_deg + axis * HELM_RATE_DEG_S * dt, -HELM_MAX_OFFSET_DEG, HELM_MAX_OFFSET_DEG)
	elif autopilot or centring:
		offset_deg = move_toward(offset_deg, 0.0, CENTRE_RATE_DEG_S * dt)
		if offset_deg == 0.0:
			centring = false
	if not is_finite(course_deg):
		return heading_deg
	var desired := fposmod(course_deg + offset_deg, 360.0)
	if not is_finite(heading_deg):
		# Scene start: the boat is placed on its course; nothing is turning yet.
		heading_deg = desired
		return heading_deg
	var diff := fposmod(desired - heading_deg + 180.0, 360.0) - 180.0
	var cap := YAW_RATE_MAX_DEG_S * dt
	heading_deg = fposmod(heading_deg + clampf(diff, -cap, cap), 360.0)
	return heading_deg

## Moves the user boom angle. Without a finite trim target (no wind) the
## sheet stays as it is: there is no reference to start from.
func update_sheet(sheet_axis: float, target_deg: float, dt_s: float) -> void:
	var dt := dt_s if is_finite(dt_s) and dt_s > 0.0 else 0.0
	var axis := clampf(sheet_axis, -1.0, 1.0) if is_finite(sheet_axis) else 0.0
	if axis == 0.0:
		return
	if not is_finite(sheet_deg):
		if not is_finite(target_deg):
			return
		sheet_deg = target_deg
	sheet_deg = clampf(sheet_deg - axis * SHEET_RATE_DEG_S * dt, SHEET_MIN_DEG, SHEET_MAX_DEG)

## Boom angle to draw: the user angle, or the target when automatic.
func boom_deg(target_deg: float) -> float:
	return sheet_deg if is_finite(sheet_deg) else target_deg

## over: boom further in than the target. eased: further out.
func trim_state(target_deg: float) -> String:
	if not is_finite(target_deg):
		return TRIM_NA
	if not is_finite(sheet_deg):
		return TRIM_OK
	var d := sheet_deg - target_deg
	if d < -TRIM_TOLERANCE_DEG:
		return TRIM_OVER
	if d > TRIM_TOLERANCE_DEG:
		return TRIM_EASED
	return TRIM_OK

static func trim_line(lang: String, state: String) -> String:
	var fr := lang == "fr"
	var word := TRIM_NA
	match state:
		TRIM_OVER: word = "bordée" if fr else "over-trimmed"
		TRIM_EASED: word = "choquée" if fr else "eased"
		TRIM_OK: word = "réglée" if fr else "trimmed"
	return ("Écoute : %s" if fr else "Sheet: %s") % word

func helm_line(lang: String) -> String:
	var fr := lang == "fr"
	var hdg := "n/a" if not is_finite(heading_deg) else "%03d" % (int(round(fposmod(heading_deg, 360.0))) % 360)
	if autopilot:
		return ("Barre : pilote auto  ·  cap %s°" if fr else "Helm: autopilot  ·  heading %s°") % hdg
	return ("Barre : manuelle %+.0f°  ·  cap %s°" if fr else "Helm: manual %+.0f°  ·  heading %s°") % [offset_deg, hdg]
