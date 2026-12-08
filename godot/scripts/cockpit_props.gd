extends RefCounted
## Home-made cockpit props. No downloaded model and no texture.
## Meshes are built in cockpit space, then parented under the PICO-20 anchors.
## -Z is the bow. +X is starboard. Y is up.
## The wheel ring and pedestal already exist in boat_mesh.gd. This file adds
## spokes, a hub and a pivot so the wheel is a helm, plus the other props.
## Every length that is not already a CockpitLayout constant is an ESTIMATE.

const SPOKE_COUNT := 6
const SPOKE_WIDTH_M := 0.028
const HUB_RADIUS_M := 0.045
const WINCH_RADIUS_M := 0.07
const WINCH_HEIGHT_M := 0.12
const WINCH_SEGS := 6
const CLEAT_LENGTH_M := 0.16
const CLEAT_WIDTH_M := 0.035
const CLEAT_HEIGHT_M := 0.03
const BENCH_WIDTH_M := 0.42
const BENCH_DEPTH_M := 1.15
const BENCH_CUSHION_M := 0.06
const TABLE_WIDTH_M := 0.55
const TABLE_DEPTH_M := 0.40
const TABLE_THICKNESS_M := 0.03
const TABLE_HEIGHT_M := 0.62
const STEP_WIDTH_M := 0.50
const STEP_DEPTH_M := 0.28
const STEP_HEIGHT_M := 0.16
const POD_WIDTH_M := 0.36
const POD_HEIGHT_M := 0.16
const POD_DEPTH_M := 0.04

var props_tris := 0
var props_draws := 0
var pod_top_y := 0.0
var panel_top_y := 0.0

func attach(layout: Node3D) -> void:
	var dark_mat := _material(layout, "Fittings")
	var cloth_mat := _material(layout, "Boom/Sail")
	var helm := layout.get_node("Helm") as Node3D
	var panel := layout.get_node("Instruments_Panel") as Node3D
	var bridge := layout.get_node("Bridgedeck") as Node3D
	var port := layout.get_node("Hull_Port") as Node3D
	var stbd := layout.get_node("Hull_Starboard") as Node3D

	var pivot := Node3D.new()
	pivot.name = "HelmWheel"
	pivot.position = Vector3.ZERO
	helm.add_child(pivot)
	_add(pivot, "HelmSpokes", _spokes(layout, helm.position), dark_mat)

	_add(panel, "InstrumentPod", _pod(layout, panel.position), _material(layout, "Deck"))
	_add(bridge, "CockpitHardware", _hardware(layout), dark_mat)
	_add(port, "BenchPort", _bench(layout, -1.0, port.position), cloth_mat)
	_add(stbd, "BenchStarboard", _bench(layout, 1.0, stbd.position), cloth_mat)
	_mark(helm, "Pedestal", Vector3(0.0, (float(layout.SOLE_TOP_M) - helm.position.y) * 0.5, 0.0))
	_mark(bridge, "Winches", Vector3(-1.6, float(layout.SOLE_TOP_M) + float(layout.COAMING_HEIGHT_M) - bridge.position.y, helm.position.z - 0.15 - bridge.position.z))
	_mark(bridge, "Cleats", Vector3(-1.6, float(layout.SOLE_TOP_M) + float(layout.COAMING_HEIGHT_M) - bridge.position.y, helm.position.z + 0.55 - bridge.position.z))
	_mark(bridge, "CockpitTable", Vector3(0.0, float(layout.SOLE_TOP_M) + TABLE_HEIGHT_M - bridge.position.y, float(layout.COCKPIT_STATION_Z_M) + 0.75 - bridge.position.z))
	var step_z := float(layout.COCKPIT_STATION_Z_M) - float(layout.COCKPIT_FLOOR_LENGTH_M) * 0.5 + STEP_DEPTH_M * 0.5 + 0.05
	_mark(bridge, "CompanionwayStep", Vector3(0.0, float(layout.SOLE_TOP_M) + STEP_HEIGHT_M - bridge.position.y, step_z - bridge.position.z))
	_count(layout)

func _mark(parent: Node3D, node_name: String, local_pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = node_name
	n.position = local_pos
	parent.add_child(n)

func _material(layout: Node3D, path: String) -> Material:
	var mi := layout.get_node_or_null(path) as MeshInstance3D
	if mi != null and mi.material_override != null:
		return mi.material_override
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.73, 0.75, 0.77)
	mat.roughness = 0.8
	return mat

func _add(parent: Node3D, node_name: String, mesh: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)

func _helm(layout: Node3D) -> Vector3:
	return Vector3(0.0, float(layout.SOLE_TOP_M) + float(layout.HELM_ABOVE_SOLE_M), float(layout.COCKPIT_STATION_Z_M) - float(layout.HELM_FORWARD_OF_SEAT_M))

func _spokes(layout: Node3D, origin: Vector3) -> ArrayMesh:
	var st := _begin()
	var helm := _helm(layout)
	var radius := float(layout.WHEEL_DIAMETER_M) * 0.5 * float(layout.WHEEL_INNER_FRACTION)
	var hz := float(layout.WHEEL_THICKNESS_M) * 0.35
	var hw := SPOKE_WIDTH_M * 0.5
	for i in SPOKE_COUNT:
		var a := TAU * float(i) / float(SPOKE_COUNT)
		var dir := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-sin(a), cos(a), 0.0)
		var r0 := HUB_RADIUS_M
		var p0 := helm + dir * r0
		var p1 := helm + dir * radius
		_slab_oriented(st, p0, p1, side, hw, hz)
	_cylinder(st, helm, HUB_RADIUS_M, hz * 1.4, 6, Vector3(0, 0, 1))
	return _commit_local(st, origin)

func _pod(layout: Node3D, origin: Vector3) -> ArrayMesh:
	var st := _begin()
	var panel_c := _helm(layout) + Vector3(0.0, float(layout.INSTRUMENTS_ABOVE_HELM_M), 0.0)
	panel_top_y = panel_c.y + float(layout.PANEL_HEIGHT_M) * 0.5
	# Blank pod on the aft face of the existing panel. It stays inside the panel height.
	var aft := float(layout.PANEL_THICKNESS_M) * 0.5 + POD_DEPTH_M * 0.5
	var c := panel_c + Vector3(0.38, -0.08, aft + 0.01)
	var h := Vector3(POD_WIDTH_M, POD_HEIGHT_M, POD_DEPTH_M) * 0.5
	pod_top_y = c.y + h.y
	if pod_top_y > panel_top_y:
		c.y -= pod_top_y - panel_top_y
		pod_top_y = panel_top_y
	_slab(st, c - h, c + h)
	return _commit_local(st, origin)

func _hardware(layout: Node3D) -> ArrayMesh:
	var st := _begin()
	var sole := float(layout.SOLE_TOP_M)
	var coaming := sole + float(layout.COAMING_HEIGHT_M)
	var z := float(layout.COCKPIT_STATION_Z_M) - float(layout.HELM_FORWARD_OF_SEAT_M)
	var x := (BoatSpec.BEAM_M - 2.0 * float(layout.COCKPIT_SIDE_INSET_M)) * 0.5 - 0.18
	for side_v in [-1.0, 1.0]:
		var side := float(side_v)
		_cylinder(st, Vector3(side * x, coaming + WINCH_HEIGHT_M * 0.5, z - 0.15), WINCH_RADIUS_M, WINCH_HEIGHT_M * 0.5, WINCH_SEGS, Vector3.UP)
		var cx := side * (x - 0.28)
		var cz := z + 0.55
		var c := Vector3(cx, coaming + CLEAT_HEIGHT_M * 0.5, cz)
		var h := Vector3(CLEAT_WIDTH_M, CLEAT_HEIGHT_M, CLEAT_LENGTH_M) * 0.5
		_slab(st, c - h, c + h)
	_table_and_step_into(st, layout)
	var bridge := layout.get_node("Bridgedeck") as Node3D
	return _commit_local(st, bridge.position)

func _bench(layout: Node3D, side: float, origin: Vector3) -> ArrayMesh:
	var st := _begin()
	var sole := float(layout.SOLE_TOP_M)
	var seat_top := sole + float(layout.SEAT_HEIGHT_M)
	var x := side * ((BoatSpec.BEAM_M - 2.0 * float(layout.COCKPIT_SIDE_INSET_M)) * 0.5 - BENCH_WIDTH_M * 0.5 - 0.06)
	var z := float(layout.COCKPIT_STATION_Z_M) + 0.15
	var base_h := seat_top - sole - BENCH_CUSHION_M
	var base_c := Vector3(x, sole + base_h * 0.5, z)
	var base_half := Vector3(BENCH_WIDTH_M, base_h, BENCH_DEPTH_M) * 0.5
	_slab(st, base_c - base_half, base_c + base_half)
	var cush_c := Vector3(x, seat_top - BENCH_CUSHION_M * 0.5, z)
	var cush_half := Vector3(BENCH_WIDTH_M + 0.02, BENCH_CUSHION_M, BENCH_DEPTH_M + 0.02) * 0.5
	_slab(st, cush_c - cush_half, cush_c + cush_half)
	return _commit_local(st, origin)

func _table_and_step_into(st: SurfaceTool, layout: Node3D) -> void:
	var sole := float(layout.SOLE_TOP_M)
	# Table just forward of the helm seat, on the centreline.
	var tz := float(layout.COCKPIT_STATION_Z_M) + 0.75
	var top := sole + TABLE_HEIGHT_M
	var tc := Vector3(0.0, top - TABLE_THICKNESS_M * 0.5, tz)
	var th := Vector3(TABLE_WIDTH_M, TABLE_THICKNESS_M, TABLE_DEPTH_M) * 0.5
	_slab(st, tc - th, tc + th)
	var leg := 0.05
	var leg_h := TABLE_HEIGHT_M - TABLE_THICKNESS_M
	var lc := Vector3(0.0, sole + leg_h * 0.5, tz)
	_slab(st, lc - Vector3(leg, leg_h, leg) * 0.5, lc + Vector3(leg, leg_h, leg) * 0.5)
	# Companionway step at the forward end of the cockpit sole.
	var half_len := float(layout.COCKPIT_FLOOR_LENGTH_M) * 0.5
	var step_z := float(layout.COCKPIT_STATION_Z_M) - half_len + STEP_DEPTH_M * 0.5 + 0.05
	var sc := Vector3(0.0, sole + STEP_HEIGHT_M * 0.5, step_z)
	var sh := Vector3(STEP_WIDTH_M, STEP_HEIGHT_M, STEP_DEPTH_M) * 0.5
	_slab(st, sc - sh, sc + sh)

func _count(layout: Node3D) -> void:
	props_tris = 0
	props_draws = 0
	for path in ["Helm/HelmWheel/HelmSpokes", "Instruments_Panel/InstrumentPod", "Bridgedeck/CockpitHardware", "Hull_Port/BenchPort", "Hull_Starboard/BenchStarboard"]:
		var mi := layout.get_node_or_null(path) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		props_draws += mi.mesh.get_surface_count()
		for s in mi.mesh.get_surface_count():
			props_tris += _tris(mi.mesh, s)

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

func _commit_local(st: SurfaceTool, origin: Vector3) -> ArrayMesh:
	st.generate_normals()
	var mesh := st.commit()
	if origin.is_zero_approx():
		return mesh
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] = verts[i] - origin
		arrays[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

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

func _quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	_tri_out(st, a, b, c, hint)
	_tri_out(st, a, c, d, hint)

func _slab(st: SurfaceTool, mn: Vector3, mx: Vector3) -> void:
	var a := Vector3(mn.x, mn.y, mn.z)
	var b := Vector3(mx.x, mn.y, mn.z)
	var c := Vector3(mx.x, mx.y, mn.z)
	var d := Vector3(mn.x, mx.y, mn.z)
	var e := Vector3(mn.x, mn.y, mx.z)
	var f := Vector3(mx.x, mn.y, mx.z)
	var g := Vector3(mx.x, mx.y, mx.z)
	var h := Vector3(mn.x, mx.y, mx.z)
	_quad_out(st, a, b, c, d, Vector3(0, 0, -1))
	_quad_out(st, f, e, h, g, Vector3(0, 0, 1))
	_quad_out(st, e, a, d, h, Vector3(-1, 0, 0))
	_quad_out(st, b, f, g, c, Vector3(1, 0, 0))
	_quad_out(st, d, c, g, h, Vector3.UP)
	_quad_out(st, e, f, b, a, Vector3.DOWN)

func _slab_oriented(st: SurfaceTool, p0: Vector3, p1: Vector3, side: Vector3, hw: float, hz: float) -> void:
	var s := side.normalized() * hw
	var z := Vector3(0, 0, hz)
	var a := p0 - s
	var b := p1 - s
	var c := p1 + s
	var d := p0 + s
	_quad_out(st, a + z, b + z, c + z, d + z, Vector3(0, 0, 1))
	_quad_out(st, d - z, c - z, b - z, a - z, Vector3(0, 0, -1))
	_quad_out(st, a - z, b - z, b + z, a + z, -side)
	_quad_out(st, d + z, c + z, c - z, d - z, side)
	var along := (p1 - p0).normalized()
	_quad_out(st, a - z, a + z, d + z, d - z, -along)
	_quad_out(st, b + z, b - z, c - z, c + z, along)

func _cylinder(st: SurfaceTool, center: Vector3, radius: float, half: float, segs: int, axis: Vector3) -> void:
	var ax := axis.normalized()
	var helper := Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := ax.cross(helper).normalized()
	var v := ax.cross(u).normalized()
	var a_ring: Array[Vector3] = []
	var b_ring: Array[Vector3] = []
	for i in segs:
		var ang := TAU * float(i) / float(segs)
		var radial := u * cos(ang) * radius + v * sin(ang) * radius
		a_ring.append(center - ax * half + radial)
		b_ring.append(center + ax * half + radial)
	for i in segs:
		var j := (i + 1) % segs
		var mid := (a_ring[i] + a_ring[j] + b_ring[j] + b_ring[i]) * 0.25
		_quad_out(st, a_ring[i], a_ring[j], b_ring[j], b_ring[i], mid - center)
		_tri_out(st, center - ax * half, a_ring[j], a_ring[i], -ax)
		_tri_out(st, center + ax * half, b_ring[i], b_ring[j], ax)
