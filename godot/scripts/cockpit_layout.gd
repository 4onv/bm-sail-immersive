class_name CockpitLayout
extends Node3D
## Generic 46 ft cruising catamaran. The mesh is built at load by boat_mesh.gd.
## Published scale is only BoatSpec (docs/POLAR_SOURCES.md): LOA, beam, draft.
## Every other length is an ESTIMATE. A midpoint of a cited human-body range
## is not a percentile and not a production-boat figure. A layout choice has
## no source. -Z is the bow. +X is starboard. Y is up. The waterline is Y = 0.
##
## Human-body ranges are NASA OCHMO-HB-004 Revision A (approved 2023-12-20),
## Table 1, minimal clothing. Centimetres on that table are converted to
## metres by dividing by 100. Read 2026-12-07:
## https://www.nasa.gov/wp-content/uploads/2023/12/ochmo-hb-004-rev-a-dec2023.pdf
## Footnotes 2 and 3 (add 6% sitting / 3% standing for microgravity spinal
## elongation) are not applied. OCHMO-TB-049 (read the same day) gives no
## standing eye-height figure:
## https://www.nasa.gov/wp-content/uploads/2025/07/ochmo-tb-049-anthropometrics.pdf

const ANCHOR_NAMES: PackedStringArray = [
	"Origin_Seated",
	"Origin_Standing",
	"Helm",
	"Instruments_Panel",
	"Sail_View_Target",
	"Hull_Port",
	"Hull_Starboard",
	"Bridgedeck",
]

## Seated is the default. The in-headset toggle is PICO-51, not this scene.
## Debug: set the environment variable BMSAIL_STANDING_ORIGIN to 1.
const USE_STANDING_ORIGIN := false

## ESTIMATE (existing PICO-10 design value, not a measurement).
## The helm XROrigin3D stays at this height. Local OpenXR puts the tracked
## head on that node. See godot/scripts/xr_boot.gd.
const SEATED_ORIGIN_Y_M := 1.25

## ESTIMATE (layout choice, no source). Aft of midships. Same Z the helm
## used before this scene. Not a published cockpit position.
const COCKPIT_STATION_Z_M := 3.6

## Existing desktop-fallback offset on the camera, local to the XR origin.
## ESTIMATE (existing PICO-10 design value, not a measured eye height).
## main.gd keeps Vector3(0, 1.6, 0). XR tracking replaces it when use_xr is on.
const DESKTOP_EYE_LOCAL_M := Vector3(0.0, 1.6, 0.0)

## Table 1 "Popliteal Height, Sitting", application "Height of seat pan":
## 0.330 m to 0.500 m. ESTIMATE: midpoint, to the millimetre.
const SEAT_HEIGHT_M := 0.415

## Table 1 "Eye Height, Sitting", application "Placement of panels to be
## within line-of-sight": 0.665 m to 0.889 m. ESTIMATE: midpoint, applied
## here as height above the seat surface (a floor-to-eye reading of that
## range would sit inside the seat-pan range on the same table).
const SEATED_EYE_ABOVE_SEAT_M := 0.777

## ESTIMATE. Sum of the two midpoints above. Not a row in the handbook.
const SEATED_EYE_ABOVE_SOLE_M := 1.192

## ESTIMATE (layout choice, no source). No standing eye-height row was on
## the pages read for this task.
const STANDING_ABOVE_SEATED_EYE_M := 0.40

## ESTIMATE. Seated eye height above the sole plus STANDING_ABOVE_SEATED_EYE_M.
## Not a published standing eye height.
const STANDING_EYE_ABOVE_SOLE_M := 1.592

## Table 1 "Buttock-Knee Length, Sitting", application "Placement of panels
## in front of subject": 0.521 m to 0.699 m. ESTIMATE: midpoint, used as the
## horizontal distance from the seated station to the wheel and the panel.
const HELM_FORWARD_OF_SEAT_M := 0.610

## ESTIMATE (layout choice, no source). Wheel centre above the cockpit sole.
## Table 1 knee height was not used: that row is knee height, not a wheel.
const HELM_ABOVE_SOLE_M := 0.95

## ESTIMATE (layout choice, no source). Previous primitive hull diameter
## (radius 0.62 m). Not a published hull beam.
const HULL_WIDTH_M := 1.24

## ESTIMATE (layout choice, no source). Previous grey-box deck.
const BRIDGEDECK_CENTER_Y_M := 1.05
const BRIDGEDECK_THICKNESS_M := 0.25
const BRIDGEDECK_LENGTH_FRACTION := 0.62
const BRIDGEDECK_Z_M := 0.4

## ESTIMATE (layout choice, no source). Top of the previous deck:
## center 1.05 m plus half of 0.25 m.
const BRIDGEDECK_TOP_M := 1.175

## ESTIMATE (layout choice, no source). Thin pad on the deck in the cockpit.
const COCKPIT_PAD_THICKNESS_M := 0.05
const COCKPIT_FLOOR_LENGTH_M := 3.6
const COCKPIT_SIDE_INSET_M := 1.1

## ESTIMATE. Sole the seat and helm are measured from: deck top plus the pad.
const SOLE_TOP_M := 1.225

## ESTIMATE (layout choice, no source).
const SEAT_CUSHION_THICKNESS_M := 0.05
const WHEEL_DIAMETER_M := 0.56
const WHEEL_THICKNESS_M := 0.08
const PEDESTAL_WIDTH_M := 0.12
const INSTRUMENTS_ABOVE_HELM_M := 0.28
const PANEL_WIDTH_M := 1.20
const PANEL_HEIGHT_M := 0.40
const PANEL_THICKNESS_M := 0.05
const MAST_Z_M := -1.4
## ESTIMATE (layout choice, no source). Carried from the previous grey box so
## Sail_View_Target stays on the spar. Not a measured mast height and not a
## published figure.
const MAST_HEIGHT_M := 18.0
const MAST_THICKNESS_M := 0.16
const BOOM_Y_M := 3.0
const BOOM_THICKNESS_M := 0.12
const SAIL_LUFF_M := 15.0
const SAIL_FOOT_M := 6.0
const SAIL_VIEW_Y_M := 4.5
const CABIN_HEIGHT_M := 1.0
const CABIN_SIDE_INSET_M := 1.0
const CABIN_LENGTH_FRACTION := 0.34
const CABIN_Z_M := -1.2
const LEG_THICKNESS_M := 0.04

## ESTIMATE (layout choice, no source). Canoe-body bottom. The stub keel,
## not this shell, reaches BoatSpec.DRAFT_M. Not a published lines draft.
const HULL_CANOE_DRAFT_M := 1.15

## ESTIMATE (layout choice, no source). Lower stem sits this far aft of the
## deck nose. The bow rakes. Not a vertical stem and not a builder profile.
const STEM_RAKE_M := 1.15

## ESTIMATE (layout choice, no source). Transom half-breadth / hull half-breadth.
## The stern is cut off, not pointed.
const TRANSOM_BREADTH_FRACTION := 0.70

## ESTIMATE (layout choice, no source). Station from bow (0) to stern (1)
## where the hull is widest. Not a published prismatic coefficient.
const HULL_MAX_BEAM_STATION := 0.45

## ESTIMATE (layout choice, no source). Unitless entry fullness. Higher is finer.
## Not a published lines coefficient.
const HULL_ENTRY_POWER := 1.55

## ESTIMATE (layout choice, no source). Rocker has faded by this station.
const HULL_FOREFOOT_STATION := 0.24

## ESTIMATE (layout choice, no source). Unitless. How quickly the forefoot
## rises toward the stem.
const HULL_FOREFOOT_POWER := 1.35

## ESTIMATE (layout choice, no source). Stern rocker starts at this station.
const HULL_STERN_ROCKER_STATION := 0.82

## ESTIMATE (layout choice, no source). Fraction of canoe-body depth the keel
## has risen at the transom.
const HULL_TRANSOM_ROCKER := 0.22

## ESTIMATE (layout choice, no source). Stem rake has faded by this station.
const HULL_RAKE_STATION := 0.30

## ESTIMATE (layout choice, no source). Stub-keel chord, thickness, station
## and tip chord as a fraction of the root chord. The tip is at the published draft.
const KEEL_CHORD_M := 1.10
const KEEL_THICKNESS_M := 0.10
const KEEL_STATION := 0.50
const KEEL_TIP_FRACTION := 0.64

## ESTIMATE (layout choice, no source). How far the fin root is pushed up into
## the canoe body so the shell and the fin meet.
const KEEL_ROOT_INSET_M := 0.04

## ESTIMATE (layout choice, no source). Rudder chord, thickness, station and
## tip fraction. Same draft as the stub keel. Not a copied blade plan.
const RUDDER_CHORD_M := 0.42
const RUDDER_THICKNESS_M := 0.06
const RUDDER_STATION := 0.93
const RUDDER_TIP_FRACTION := 0.60

## ESTIMATE (layout choice, no source). Two foredeck nets. Sag is below the
## deck edge. The gap is the open slot on the centreline. The bow inset keeps
## the lacing aft of the stem.
const TRAMPOLINE_SAG_M := 0.08
const TRAMPOLINE_CENTER_GAP_M := 0.20
const TRAMPOLINE_BOW_INSET_M := 0.70

## ESTIMATE (layout choice, no source). Cockpit coaming above the sole.
## No roof: the aft end of the well is open.
const COAMING_HEIGHT_M := 0.32
const COAMING_THICKNESS_M := 0.08

## ESTIMATE (layout choice, no source). One plain band on the coachroof.
## Not a window grid. Proud of the shell so the faces do not flicker.
const WINDOW_BAND_HEIGHT_M := 0.28
const WINDOW_BAND_LIFT_M := 0.38
const WINDOW_BAND_PROUD_M := 0.012

## ESTIMATE (layout choice, no source). Coachroof front face leans aft by this
## much from the deck to the roof. The cockpit aft of the cabin has no hard top.
const COACHROOF_RAKE_M := 0.55

## ESTIMATE (layout choice, no source). Masthead thickness / base thickness.
## Mast height stays MAST_HEIGHT_M and is not a published spar length.
const MAST_HEAD_FRACTION := 0.55

## ESTIMATE (layout choice, no source). Boom tip thickness / root thickness.
const BOOM_TIP_FRACTION := 0.62

## ESTIMATE (layout choice, no source). Lateral belly of the mainsail.
## Not the published sail area.
const SAIL_CAMBER_M := 0.35

## ESTIMATE (layout choice, no source). Inner radius / outer radius of the wheel.
const WHEEL_INNER_FRACTION := 0.72

## Table 1 "Hip Breadth, Sitting", application "Width of seat pan":
## 0.315 m to 0.465 m. ESTIMATE: midpoint.
const SEAT_WIDTH_M := 0.390

## Table 1 "Buttock-Popliteal Length, Sitting", application "Length of seat pan":
## 0.422 m to 0.572 m. ESTIMATE: midpoint.
const SEAT_DEPTH_M := 0.497

func selected_origin_name() -> String:
	if USE_STANDING_ORIGIN or OS.get_environment("BMSAIL_STANDING_ORIGIN") == "1":
		return "Origin_Standing"
	return "Origin_Seated"

func boat_name_text() -> String:
	return BoatSpec.NAME_EN + "\n" + BoatSpec.NAME_FR

func _ready() -> void:
	_place_anchors()
	_build_meshes()

func _place_anchors() -> void:
	_anchor("Origin_Seated", Vector3(0.0, SEATED_ORIGIN_Y_M, COCKPIT_STATION_Z_M))
	_anchor("Origin_Standing", Vector3(0.0, SEATED_ORIGIN_Y_M + STANDING_ABOVE_SEATED_EYE_M, COCKPIT_STATION_Z_M))
	var helm := Vector3(0.0, SOLE_TOP_M + HELM_ABOVE_SOLE_M, COCKPIT_STATION_Z_M - HELM_FORWARD_OF_SEAT_M)
	_anchor("Helm", helm)
	_anchor("Instruments_Panel", helm + Vector3(0.0, INSTRUMENTS_ABOVE_HELM_M, 0.0))
	# Point on the mast and on the sail luff, in front of the seated helm.
	_anchor("Sail_View_Target", Vector3(0.0, SAIL_VIEW_Y_M, MAST_Z_M))
	var hull_x := (BoatSpec.BEAM_M - HULL_WIDTH_M) * 0.5
	var hull_y := (BRIDGEDECK_TOP_M - BoatSpec.DRAFT_M) * 0.5
	_anchor("Hull_Port", Vector3(-hull_x, hull_y, 0.0))
	_anchor("Hull_Starboard", Vector3(hull_x, hull_y, 0.0))
	_anchor("Bridgedeck", Vector3(0.0, BRIDGEDECK_CENTER_Y_M, BRIDGEDECK_Z_M))

func _anchor(node_name: String, pos: Vector3) -> Node3D:
	var n := get_node_or_null(node_name) as Node3D
	if n == null:
		push_error("cockpit anchor missing: " + node_name)
		return null
	n.position = pos
	if n is Marker3D:
		(n as Marker3D).gizmo_extents = 0.35
	return n

func _build_meshes() -> void:
	# Home-made ArrayMesh. Anchors above are not moved.
	preload("res://scripts/boat_mesh.gd").new().attach(self)
	preload("res://scripts/cockpit_props.gd").new().attach(self)

func combined_mesh_aabb() -> AABB:
	var box := AABB()
	var started := false
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var part := _world_aabb(n as MeshInstance3D)
			if not started:
				box = part
				started = true
			else:
				box = box.merge(part)
	return box

func _world_aabb(mi: MeshInstance3D) -> AABB:
	var local := mi.get_aabb()
	var xf := mi.global_transform
	var origin := local.position
	var size := local.size
	var box := AABB(xf * origin, Vector3.ZERO)
	for ix in 2:
		for iy in 2:
			for iz in 2:
				var corner := origin + Vector3(size.x * float(ix), size.y * float(iy), size.z * float(iz))
				box = box.expand(xf * corner)
	return box
