extends RefCounted
## Home-made sail camber, bow waves, wake and rigging lines.
## Visual only. Does not change boat speed, heel, trim rules or the ocean mesh.
## Shape coefficients below are ESTIMATES (visual choice, no source).
## -Z is the bow. +X is starboard. Y is up. Waterline is Y = 0.

## ESTIMATE. Camber fraction when the boom is sheeted in (8 deg).
const CAMBER_IN_FRACTION := 0.35
## ESTIMATE. Camber fraction when the boom is eased out (88 deg).
const CAMBER_OUT_FRACTION := 1.0
const BOOM_IN_DEG := 8.0
const BOOM_OUT_DEG := 88.0
## ESTIMATE. Wake length in metres at 1 kn, before the sea-state scale.
const WAKE_LENGTH_PER_KN_M := 1.6
## ESTIMATE. Wake half-width in metres at 1 kn.
const WAKE_WIDTH_PER_KN_M := 0.18
## ESTIMATE. Bow-wave length in metres at 1 kn.
const BOW_LENGTH_PER_KN_M := 0.35
const LINE_RADIUS_M := 0.015

var boat: Node3D
var sail: MeshInstance3D
var boom: Node3D
var rigging: MeshInstance3D
var wake: MeshInstance3D
var last_camber_m := NAN
var last_boom_deg := NAN
var wake_on := false
var added_tris := 0
var added_draws := 0

func attach(boat_node: Node3D) -> void:
	boat = boat_node
	boom = boat.get_node_or_null("Cockpit/Boom") as Node3D
	sail = boat.get_node_or_null("Cockpit/Boom/Sail") as MeshInstance3D
	var cockpit := boat.get_node_or_null("Cockpit") as Node3D
	if cockpit == null:
		return
	var dark := _mat(cockpit, "Fittings")
	var deck := _mat(cockpit, "Deck")
	rigging = MeshInstance3D.new()
	rigging.name = "RiggingLines"
	rigging.material_override = dark
	cockpit.add_child(rigging)
	wake = MeshInstance3D.new()
	wake.name = "BowWaveWake"
	wake.material_override = deck
	cockpit.add_child(wake)
	wake.visible = false
	_build_rigging(0.0)
	_count()

func apply(boom_deg: float, wind_from_port: bool, speed_kn: float, sea: Dictionary, _heel_deg: float) -> void:
	_apply_sail(boom_deg, wind_from_port)
	_apply_wake(speed_kn, sea)
	if is_finite(boom_deg):
		var yaw := boom_deg if wind_from_port else -boom_deg
		_build_rigging(yaw)
	_count()

func camber_m() -> float:
	if sail == null or sail.mesh == null:
		return NAN
	var peak := 0.0
	for s in sail.mesh.get_surface_count():
		var arrays: Array = sail.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for p in verts:
			if absf(p.x) > absf(peak):
				peak = p.x
	return peak

func _apply_sail(boom_deg: float, wind_from_port: bool) -> void:
	if sail == null or not is_finite(boom_deg):
		return
	var span := BOOM_OUT_DEG - BOOM_IN_DEG
	var t := clampf((absf(boom_deg) - BOOM_IN_DEG) / span, 0.0, 1.0)
	var frac := lerpf(CAMBER_IN_FRACTION, CAMBER_OUT_FRACTION, t)
	var sign := 1.0 if wind_from_port else -1.0
	var camber := float(CockpitLayout.SAIL_CAMBER_M) * frac * sign
	sail.mesh = _sail_mesh(camber)
	last_camber_m = camber
	last_boom_deg = boom_deg

func _sail_mesh(camber: float) -> ArrayMesh:
	var st := _begin()
	var nu := 4
	var nv := 6
	var grid: Array = []
	for iv in nv + 1:
		var row: Array[Vector3] = []
		var v := float(iv) / float(nv)
		for iu in nu + 1:
			var u := float(iu) / float(nu)
			var z := u * float(CockpitLayout.SAIL_FOOT_M) * (1.0 - v)
			var y := v * float(CockpitLayout.SAIL_LUFF_M)
			var x := sin(PI * u) * sin(PI * v) * camber
			row.append(Vector3(x, y, z))
		grid.append(row)
	for iv in nv:
		for iu in nu:
			var a: Vector3 = grid[iv][iu]
			var b: Vector3 = grid[iv][iu + 1]
			var c: Vector3 = grid[iv + 1][iu + 1]
			var d: Vector3 = grid[iv + 1][iu]
			_quad_out(st, a, b, c, d, Vector3.RIGHT if camber >= 0.0 else Vector3.LEFT)
	return _commit(st)

func _apply_wake(speed_kn: float, sea: Dictionary) -> void:
	if wake == null:
		return
	var absent := bool(sea.get("absent", true))
	var hs := float(sea.get("hs", NAN))
	var off := absent or not is_finite(speed_kn) or speed_kn <= 0.0 or not is_finite(hs) or hs < 0.0
	wake_on = not off
	wake.visible = wake_on
	if off:
		wake.mesh = null
		return
	# Size follows the computed speed and the baked height. No default speed or height.
	var sea_scale := 1.0 + hs
	var length := WAKE_LENGTH_PER_KN_M * speed_kn * sea_scale
	var width := WAKE_WIDTH_PER_KN_M * speed_kn * sea_scale
	var bow_len := BOW_LENGTH_PER_KN_M * speed_kn * sea_scale
	var st := _begin()
	var loa := BoatSpec.LOA_M
	var hull_x := (BoatSpec.BEAM_M - float(CockpitLayout.HULL_WIDTH_M)) * 0.5
	var bow_z := -loa * 0.5
	var stern_z := loa * 0.5
	var y := 0.04
	for side in [-1.0, 1.0]:
		var x: float = side * hull_x
		_quad_up(st,
			Vector3(x - 0.12, y, bow_z),
			Vector3(x + 0.12, y, bow_z),
			Vector3(x + 0.22, y, bow_z - bow_len),
			Vector3(x - 0.22, y, bow_z - bow_len),
			Vector3.UP)
	# The wake runs toward +Z, opposite the bow waves, so its winding is reversed.
	_quad_up(st,
		Vector3(-0.15, y, stern_z),
		Vector3(-width, y, stern_z + length),
		Vector3(width, y, stern_z + length),
		Vector3(0.15, y, stern_z),
		Vector3.UP)
	wake.mesh = _commit(st)

func _build_rigging(boom_yaw_deg: float) -> void:
	if rigging == null:
		return
	var st := _begin()
	var deck_y := float(CockpitLayout.BRIDGEDECK_TOP_M)
	var mast_z := float(CockpitLayout.MAST_Z_M)
	var head := Vector3(0.0, deck_y + float(CockpitLayout.MAST_HEIGHT_M), mast_z)
	var bow := Vector3(0.0, deck_y, -BoatSpec.LOA_M * 0.5 + 0.4)
	_line(st, head, bow)
	var hull_x := (BoatSpec.BEAM_M - float(CockpitLayout.HULL_WIDTH_M)) * 0.5
	var chain_y := deck_y
	_line(st, head, Vector3(-hull_x, chain_y, mast_z))
	_line(st, head, Vector3(hull_x, chain_y, mast_z))
	var yaw := deg_to_rad(boom_yaw_deg)
	var foot := float(CockpitLayout.SAIL_FOOT_M)
	var boom_y := float(CockpitLayout.BOOM_Y_M)
	# Boom local +Z is aft. Yaw rotates that direction.
	# Godot +Y yaw sends local +Z toward +X, matching boat.gd set_boom.
	var tip := Vector3(0.0, boom_y, mast_z) + Vector3(sin(yaw), 0.0, cos(yaw)) * foot
	var sheet_end := Vector3(0.0, deck_y + 0.2, float(CockpitLayout.COCKPIT_STATION_Z_M) - 0.4)
	_line(st, tip, sheet_end)
	rigging.mesh = _commit(st)

func _line(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var dir := b - a
	if dir.length_squared() < 0.000001:
		return
	dir = dir.normalized()
	var helper := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := dir.cross(helper).normalized() * LINE_RADIUS_M
	var v := dir.cross(u).normalized() * LINE_RADIUS_M
	var corners := [u + v, u - v, -u - v, -u + v]
	for i in 4:
		var c0: Vector3 = corners[i]
		var c1: Vector3 = corners[(i + 1) % 4]
		_quad_out(st, a + c0, b + c0, b + c1, a + c1, c0 + c1)

func _mat(cockpit: Node3D, path: String) -> Material:
	var mi := cockpit.get_node_or_null(path) as MeshInstance3D
	if mi != null and mi.material_override != null:
		return mi.material_override
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.73, 0.75, 0.77)
	return mat

func _count() -> void:
	added_tris = 0
	added_draws = 0
	for mi in [rigging, wake]:
		if mi == null or mi.mesh == null:
			continue
		added_draws += mi.mesh.get_surface_count()
		for s in mi.mesh.get_surface_count():
			added_tris += _tris(mi.mesh, s)

func _tris(mesh: Mesh, surf: int) -> int:
	var arrays: Array = mesh.surface_get_arrays(surf)
	var idx = arrays[Mesh.ARRAY_INDEX]
	if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
		return (idx as PackedInt32Array).size() / 3
	var verts = arrays[Mesh.ARRAY_VERTEX]
	if verts is PackedVector3Array:
		return (verts as PackedVector3Array).size() / 3
	return 0

func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _commit(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()

func _vert(st: SurfaceTool, p: Vector3) -> void:
	st.set_smooth_group(-1)
	st.add_vertex(p)

func _tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.dot(hint) < 0.0:
		_vert(st, a)
		_vert(st, c)
		_vert(st, b)
	else:
		_vert(st, a)
		_vert(st, b)
		_vert(st, c)


func _quad_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, _hint: Vector3) -> void:
	# Emit the winding Godot treats as the front face from above.
	# _tri_out reorients to its hint, and that orientation faces downward here.
	_vert(st, a)
	_vert(st, c)
	_vert(st, b)
	_vert(st, a)
	_vert(st, d)
	_vert(st, c)

func _quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	_tri_out(st, a, b, c, hint)
	_tri_out(st, a, c, d, hint)
