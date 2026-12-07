class_name CockpitLayout
extends Node3D
## Grey-box cockpit for a generic 46 ft cruising catamaran.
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
	var white := _mat(Color(0.93, 0.94, 0.95))
	var grey := _mat(Color(0.55, 0.58, 0.62))
	var teak := _mat(Color(0.55, 0.40, 0.25))
	var dark := _mat(Color(0.16, 0.18, 0.22))
	var hull_size := Vector3(HULL_WIDTH_M, BRIDGEDECK_TOP_M + BoatSpec.DRAFT_M, BoatSpec.LOA_M)
	_box(get_node("Hull_Port"), hull_size, Vector3.ZERO, white, "HullMesh_Port")
	_box(get_node("Hull_Starboard"), hull_size, Vector3.ZERO, white, "HullMesh_Starboard")
	var deck_len := BoatSpec.LOA_M * BRIDGEDECK_LENGTH_FRACTION
	_box(get_node("Bridgedeck"), Vector3(BoatSpec.BEAM_M, BRIDGEDECK_THICKNESS_M, deck_len), Vector3.ZERO, grey, "BridgedeckMesh")
	var cabin_size := Vector3(BoatSpec.BEAM_M - 2.0 * CABIN_SIDE_INSET_M, CABIN_HEIGHT_M, BoatSpec.LOA_M * CABIN_LENGTH_FRACTION)
	var cabin_pos := Vector3(0.0, BRIDGEDECK_TOP_M + CABIN_HEIGHT_M * 0.5, CABIN_Z_M)
	_box(self, cabin_size, cabin_pos, white, "Cabin")
	var pad_size := Vector3(BoatSpec.BEAM_M - 2.0 * COCKPIT_SIDE_INSET_M, COCKPIT_PAD_THICKNESS_M, COCKPIT_FLOOR_LENGTH_M)
	var pad_pos := Vector3(0.0, BRIDGEDECK_TOP_M + COCKPIT_PAD_THICKNESS_M * 0.5, COCKPIT_STATION_Z_M)
	_box(self, pad_size, pad_pos, teak, "CockpitSole")
	_build_seat(teak)
	_build_helm(grey, dark)
	_build_rig(grey)

func _build_seat(teak: Material) -> void:
	var top := SOLE_TOP_M + SEAT_HEIGHT_M
	var cushion_y := top - SEAT_CUSHION_THICKNESS_M * 0.5
	_box(self, Vector3(SEAT_WIDTH_M, SEAT_CUSHION_THICKNESS_M, SEAT_DEPTH_M), Vector3(0.0, cushion_y, COCKPIT_STATION_Z_M), teak, "Seat")
	var leg_h := SEAT_HEIGHT_M - SEAT_CUSHION_THICKNESS_M
	var leg_y := SOLE_TOP_M + leg_h * 0.5
	var hx := SEAT_WIDTH_M * 0.5 - LEG_THICKNESS_M * 0.5
	var hz := SEAT_DEPTH_M * 0.5 - LEG_THICKNESS_M * 0.5
	var leg_size := Vector3(LEG_THICKNESS_M, leg_h, LEG_THICKNESS_M)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(self, leg_size, Vector3(sx * hx, leg_y, COCKPIT_STATION_Z_M + sz * hz), teak, "SeatLeg")

func _build_helm(grey: Material, dark: Material) -> void:
	var helm := get_node("Helm") as Node3D
	_box(helm, Vector3(WHEEL_DIAMETER_M, WHEEL_DIAMETER_M, WHEEL_THICKNESS_M), Vector3.ZERO, grey, "Wheel")
	var pedestal_h := HELM_ABOVE_SOLE_M - WHEEL_DIAMETER_M * 0.5
	var pedestal_y := -(HELM_ABOVE_SOLE_M + WHEEL_DIAMETER_M * 0.5) * 0.5
	_box(helm, Vector3(PEDESTAL_WIDTH_M, pedestal_h, PEDESTAL_WIDTH_M), Vector3(0.0, pedestal_y, 0.0), grey, "Pedestal")
	var panel := get_node("Instruments_Panel") as Node3D
	_box(panel, Vector3(PANEL_WIDTH_M, PANEL_HEIGHT_M, PANEL_THICKNESS_M), Vector3.ZERO, dark, "Panel")
	var label := Label3D.new()
	label.name = "BoatName"
	label.text = boat_name_text()
	label.font_size = 28
	label.pixel_size = 0.0009
	label.outline_size = 4
	label.width = PANEL_WIDTH_M * 0.9
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = Color(0.95, 0.96, 0.97)
	# Label3D faces -Z. The helmsman is aft (+Z), looking toward the bow.
	label.position = Vector3(0.0, 0.0, PANEL_THICKNESS_M)
	label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	panel.add_child(label)

func _build_rig(grey: Material) -> void:
	var mast_y := BRIDGEDECK_TOP_M + MAST_HEIGHT_M * 0.5
	_box(self, Vector3(MAST_THICKNESS_M, MAST_HEIGHT_M, MAST_THICKNESS_M), Vector3(0.0, mast_y, MAST_Z_M), grey, "Mast")
	var boom := Node3D.new()
	boom.name = "Boom"
	boom.position = Vector3(0.0, BOOM_Y_M, MAST_Z_M)
	add_child(boom)
	_box(boom, Vector3(BOOM_THICKNESS_M, BOOM_THICKNESS_M, SAIL_FOOT_M), Vector3(0.0, 0.0, SAIL_FOOT_M * 0.5), grey, "BoomMesh")
	var sail := MeshInstance3D.new()
	sail.name = "Sail"
	sail.mesh = _sail_mesh()
	var cloth := _mat(Color(0.97, 0.97, 0.94), 0.9)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	sail.material_override = cloth
	boom.add_child(sail)

func _sail_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tack := Vector3(0.0, 0.0, 0.0)
	var head := Vector3(0.0, SAIL_LUFF_M, 0.0)
	var clew := Vector3(0.0, 0.0, SAIL_FOOT_M)
	for v in [tack, head, clew]:
		st.set_normal(Vector3.RIGHT)
		st.add_vertex(v)
	return st.commit()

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

func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material, node_name: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _mat(c: Color, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
