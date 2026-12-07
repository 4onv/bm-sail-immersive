extends RefCounted
## Home-made low-poly hull, deck and rig for the generic cruising catamaran.
## Built at load with SurfaceTool. No downloaded mesh. Published numbers are
## only BoatSpec.LOA_M, BEAM_M and DRAFT_M. Every other length is a CockpitLayout
## ESTIMATE. -Z is the bow. +X is starboard. Y is up. Waterline is Y = 0.
## Godot front faces are clockwise. Each triangle is wound so its normal
## matches an outward hint, then SurfaceTool.generate_normals() fills normals.

const _SECTION_STEPS := 4

func attach(layout: Node3D) -> void:
	var sample := _sample(layout)
	var gelcoat := _flat(Color(0.93, 0.94, 0.95), 0.62)
	var deck := _flat(Color(0.73, 0.75, 0.77), 0.8)
	var dark := _flat(Color(0.16, 0.18, 0.22), 0.74)
	var cloth := _flat(Color(0.96, 0.96, 0.93), 0.9)
	# Sail is a single thin sheet. Both sides stay visible.
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(layout, "Hulls", _hulls(layout, sample), gelcoat)
	_add(layout, "Deck", _deck(layout, sample), deck)
	_add(layout, "Fittings", _fittings(layout, sample), dark)
	var boom := Node3D.new()
	boom.name = "Boom"
	boom.position = Vector3(0.0, float(layout.BOOM_Y_M), float(layout.MAST_Z_M))
	layout.add_child(boom)
	_add(boom, "BoomSpar", _boom(layout), deck)
	_add(boom, "Sail", _sail(layout), cloth)
	_name_label(layout)

func _flat(color: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	return mat

func _add(parent: Node3D, node_name: String, mesh: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)

func _name_label(layout: Node3D) -> void:
	var panel := layout.get_node("Instruments_Panel") as Node3D
	var label := Label3D.new()
	label.name = "BoatName"
	label.text = layout.boat_name_text()
	label.font_size = 28
	label.pixel_size = 0.0009
	label.outline_size = 4
	# Label3D.width is in pixels. 1.08 m across the panel at this pixel size.
	label.width = float(layout.PANEL_WIDTH_M) * 0.9 / label.pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = Color(0.95, 0.96, 0.97)
	# Label3D faces +Z. The helmsman is aft (+Z), looking toward the bow.
	label.position = Vector3(0.0, 0.0, float(layout.PANEL_THICKNESS_M))
	label.rotation_degrees = Vector3.ZERO
	panel.add_child(label)

func _sample(layout: Node3D) -> Dictionary:
	var loa := BoatSpec.LOA_M
	var z_bow := -loa * 0.5
	var half := loa * float(layout.BRIDGEDECK_LENGTH_FRACTION) * 0.5
	var t_fwd := (float(layout.BRIDGEDECK_Z_M) - half - z_bow) / loa
	var t_aft := (float(layout.BRIDGEDECK_Z_M) + half - z_bow) / loa
	var raw: Array[float] = [
		0.045, 0.09, 0.14, 0.20, t_fwd, 0.32, float(layout.HULL_MAX_BEAM_STATION),
		0.58, 0.72, t_aft, 0.90, 0.96, 1.0,
	]
	raw.sort()
	var ts := PackedFloat32Array()
	for t in raw:
		if ts.is_empty() or t - ts[ts.size() - 1] > 0.004:
			ts.append(t)
	var cx := (BoatSpec.BEAM_M - float(layout.HULL_WIDTH_M)) * 0.5
	var port: Array[PackedVector3Array] = []
	var stbd: Array[PackedVector3Array] = []
	for i in ts.size():
		port.append(_ring(-cx, ts[i], layout))
		stbd.append(_ring(cx, ts[i], layout))
	return {
		"ts": ts,
		"port": port,
		"stbd": stbd,
		"cx": cx,
		"t_fwd": t_fwd,
		"t_aft": t_aft,
	}

func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _commit(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()

func _vert(st: SurfaceTool, p: Vector3) -> void:
	# -1 is the flat smooth group (one normal per face).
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

func _half_breadth(t: float, layout: Node3D) -> float:
	var half := float(layout.HULL_WIDTH_M) * 0.5
	var peak := float(layout.HULL_MAX_BEAM_STATION)
	var frac: float
	if t <= peak:
		frac = pow(t / peak, float(layout.HULL_ENTRY_POWER))
	else:
		var u := (t - peak) / (1.0 - peak)
		frac = lerpf(1.0, float(layout.TRANSOM_BREADTH_FRACTION), u)
	return half * frac

func _keel_y(t: float, layout: Node3D) -> float:
	var sheer := float(layout.BRIDGEDECK_TOP_M)
	var bottom := -float(layout.HULL_CANOE_DRAFT_M)
	var rise := 0.0
	if t < float(layout.HULL_FOREFOOT_STATION):
		rise = pow(1.0 - t / float(layout.HULL_FOREFOOT_STATION), float(layout.HULL_FOREFOOT_POWER))
	elif t > float(layout.HULL_STERN_ROCKER_STATION):
		var u := (t - float(layout.HULL_STERN_ROCKER_STATION)) / (1.0 - float(layout.HULL_STERN_ROCKER_STATION))
		rise = float(layout.HULL_TRANSOM_ROCKER) * u
	return lerpf(bottom, sheer, rise)

func _z_at(t: float, depth: float, layout: Node3D) -> float:
	var loa := BoatSpec.LOA_M
	var z := -loa * 0.5 + t * loa
	# Sheer and topsides stay on the station plane. Only the lower keel of the
	# entry moves aft, so the stem rakes without a flared bow.
	if t < float(layout.HULL_RAKE_STATION) and depth > 0.65:
		var bow := (1.0 - t / float(layout.HULL_RAKE_STATION))
		bow = bow * bow
		z += float(layout.STEM_RAKE_M) * bow * (depth - 0.65) / 0.35
	return z

func _section_point(cx: float, t: float, side: float, u: float, layout: Node3D) -> Vector3:
	var hb := _half_breadth(t, layout)
	var sheer := float(layout.BRIDGEDECK_TOP_M)
	var keel := _keel_y(t, layout)
	var ang := u * PI * 0.5
	var x := cx + side * hb * sin(ang)
	var y := keel + (sheer - keel) * (1.0 - cos(ang))
	var depth := 0.0
	if sheer > keel + 0.001:
		depth = clampf((sheer - y) / (sheer - keel), 0.0, 1.0)
	return Vector3(x, y, _z_at(t, depth, layout))

func _ring(cx: float, t: float, layout: Node3D) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var steps := _SECTION_STEPS
	for s in range(steps, -1, -1):
		pts.append(_section_point(cx, t, -1.0, float(s) / float(steps), layout))
	for s in range(1, steps + 1):
		pts.append(_section_point(cx, t, 1.0, float(s) / float(steps), layout))
	return pts

func _hulls(layout: Node3D, sample: Dictionary) -> ArrayMesh:
	var st := _begin()
	var ts: PackedFloat32Array = sample["ts"]
	var port: Array = sample["port"]
	var stbd: Array = sample["stbd"]
	var cx := float(sample["cx"])
	_shell(st, -cx, ts, port, layout)
	_shell(st, cx, ts, stbd, layout)
	_coachroof(st, layout)
	return _commit(st)

func _shell(st: SurfaceTool, cx: float, ts: PackedFloat32Array, rings: Array, layout: Node3D) -> void:
	var stem := Vector3(cx, float(layout.BRIDGEDECK_TOP_M), -BoatSpec.LOA_M * 0.5)
	var first: PackedVector3Array = rings[0]
	var interior := Vector3(cx, float(layout.BRIDGEDECK_TOP_M) - 0.45, stem.z + 0.85)
	for i in first.size() - 1:
		var mid := (stem + first[i] + first[i + 1]) / 3.0
		_tri_out(st, stem, first[i], first[i + 1], mid - interior)
	var n_first := first.size()
	_tri_out(st, stem, first[0], first[n_first - 1], Vector3.UP)
	var t_fwd := 0.0
	var t_aft := 1.0
	# Caps are decided by the caller stations. t_fwd / t_aft are recovered
	# from the bridgedeck constants so bow and stern decks stop at the bridge.
	var loa := BoatSpec.LOA_M
	var z_bow := -loa * 0.5
	var half := loa * float(layout.BRIDGEDECK_LENGTH_FRACTION) * 0.5
	t_fwd = (float(layout.BRIDGEDECK_Z_M) - half - z_bow) / loa
	t_aft = (float(layout.BRIDGEDECK_Z_M) + half - z_bow) / loa
	for i in ts.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		_connect(st, r0, r1, cx)
		var bow := ts[i] <= t_fwd + 0.00001 and ts[i + 1] <= t_fwd + 0.00001
		var stern := ts[i] >= t_aft - 0.00001 and ts[i + 1] >= t_aft - 0.00001
		if bow or stern:
			var n := r0.size()
			_quad_out(st, r0[0], r0[n - 1], r1[n - 1], r1[0], Vector3.UP)
	var last: PackedVector3Array = rings[rings.size() - 1]
	for i in range(1, last.size() - 1):
		var mid := (last[0] + last[i] + last[i + 1]) / 3.0
		var hint := mid - Vector3(cx, mid.y, mid.z - 0.6)
		_tri_out(st, last[0], last[i], last[i + 1], hint)

func _connect(st: SurfaceTool, r0: PackedVector3Array, r1: PackedVector3Array, cx: float) -> void:
	for i in r0.size() - 1:
		var a := r0[i]
		var b := r0[i + 1]
		var c := r1[i + 1]
		var d := r1[i]
		var mid := (a + b + c + d) * 0.25
		var hint := Vector3(mid.x - cx, -0.25, 0.0)
		if hint.length_squared() < 0.0004:
			hint = Vector3.DOWN
		_quad_out(st, a, b, c, d, hint)

func _coachroof(st: SurfaceTool, layout: Node3D) -> void:
	var hx := BoatSpec.BEAM_M * 0.5 - float(layout.CABIN_SIDE_INSET_M)
	var hz := BoatSpec.LOA_M * float(layout.CABIN_LENGTH_FRACTION) * 0.5
	var z_aft := float(layout.CABIN_Z_M) + hz
	var z_bow_bottom := float(layout.CABIN_Z_M) - hz
	var z_bow_top := z_bow_bottom + float(layout.COACHROOF_RAKE_M)
	var y0 := float(layout.BRIDGEDECK_TOP_M)
	var y1 := y0 + float(layout.CABIN_HEIGHT_M)
	var bf_p := Vector3(-hx, y0, z_bow_bottom)
	var bf_s := Vector3(hx, y0, z_bow_bottom)
	var ba_p := Vector3(-hx, y0, z_aft)
	var ba_s := Vector3(hx, y0, z_aft)
	var tf_p := Vector3(-hx, y1, z_bow_top)
	var tf_s := Vector3(hx, y1, z_bow_top)
	var ta_p := Vector3(-hx, y1, z_aft)
	var ta_s := Vector3(hx, y1, z_aft)
	_quad_out(st, bf_p, bf_s, tf_s, tf_p, Vector3(0, 0, -1))
	_quad_out(st, ba_s, ba_p, ta_p, ta_s, Vector3(0, 0, 1))
	_quad_out(st, bf_p, tf_p, ta_p, ba_p, Vector3(-1, 0, 0))
	_quad_out(st, bf_s, ba_s, ta_s, tf_s, Vector3(1, 0, 0))
	_quad_out(st, tf_p, tf_s, ta_s, ta_p, Vector3.UP)

func _deck(layout: Node3D, sample: Dictionary) -> ArrayMesh:
	var st := _begin()
	var ts: PackedFloat32Array = sample["ts"]
	var port: Array = sample["port"]
	var stbd: Array = sample["stbd"]
	var t_fwd := float(sample["t_fwd"])
	var t_aft := float(sample["t_aft"])
	var top := float(layout.BRIDGEDECK_TOP_M)
	var bot := top - float(layout.BRIDGEDECK_THICKNESS_M)
	for i in ts.size() - 1:
		var on_bridge := ts[i] >= t_fwd - 0.00001 and ts[i + 1] <= t_aft + 0.00001
		var bow_cap := ts[i] <= t_fwd + 0.00001 and ts[i + 1] <= t_fwd + 0.00001
		var stern_cap := ts[i] >= t_aft - 0.00001 and ts[i + 1] >= t_aft - 0.00001
		if not on_bridge or bow_cap or stern_cap:
			continue
		var p0: PackedVector3Array = port[i]
		var p1: PackedVector3Array = port[i + 1]
		var s0: PackedVector3Array = stbd[i]
		var s1: PackedVector3Array = stbd[i + 1]
		var n := p0.size()
		_quad_out(st,
			Vector3(p0[0].x, top, p0[0].z),
			Vector3(s0[n - 1].x, top, s0[n - 1].z),
			Vector3(s1[n - 1].x, top, s1[n - 1].z),
			Vector3(p1[0].x, top, p1[0].z),
			Vector3.UP)
		_quad_out(st,
			Vector3(p0[n - 1].x, bot, p0[n - 1].z),
			Vector3(p1[n - 1].x, bot, p1[n - 1].z),
			Vector3(s1[0].x, bot, s1[0].z),
			Vector3(s0[0].x, bot, s0[0].z),
			Vector3.DOWN)
		_quad_out(st,
			Vector3(p0[n - 1].x, top, p0[n - 1].z),
			Vector3(p0[n - 1].x, bot, p0[n - 1].z),
			Vector3(p1[n - 1].x, bot, p1[n - 1].z),
			Vector3(p1[n - 1].x, top, p1[n - 1].z),
			Vector3(1, 0, 0))
		_quad_out(st,
			Vector3(s0[0].x, top, s0[0].z),
			Vector3(s1[0].x, top, s1[0].z),
			Vector3(s1[0].x, bot, s1[0].z),
			Vector3(s0[0].x, bot, s0[0].z),
			Vector3(-1, 0, 0))
	_bridge_skirt(st, ts, port, stbd, t_fwd, top, bot, Vector3(0, 0, -1))
	_bridge_skirt(st, ts, port, stbd, t_aft, top, bot, Vector3(0, 0, 1))
	_sole_and_coaming(st, layout)
	_mast(st, layout)
	_helm(st, layout)
	return _commit(st)

func _bridge_skirt(st: SurfaceTool, ts: PackedFloat32Array, port: Array, stbd: Array, station: float, top: float, bot: float, hint: Vector3) -> void:
	var idx := -1
	for i in ts.size():
		if absf(ts[i] - station) <= 0.0001:
			idx = i
			break
	if idx < 0:
		return
	var p: PackedVector3Array = port[idx]
	var s: PackedVector3Array = stbd[idx]
	var n := p.size()
	_quad_out(st,
		Vector3(p[n - 1].x, top, p[n - 1].z),
		Vector3(s[0].x, top, s[0].z),
		Vector3(s[0].x, bot, s[0].z),
		Vector3(p[n - 1].x, bot, p[n - 1].z),
		hint)

func _sole_and_coaming(st: SurfaceTool, layout: Node3D) -> void:
	var hx := BoatSpec.BEAM_M * 0.5 - float(layout.COCKPIT_SIDE_INSET_M)
	var hz := float(layout.COCKPIT_FLOOR_LENGTH_M) * 0.5
	var zc := float(layout.COCKPIT_STATION_Z_M)
	var y1 := float(layout.SOLE_TOP_M)
	var y0 := float(layout.BRIDGEDECK_TOP_M) + 0.01
	_slab(st, Vector3(-hx, y0, zc - hz), Vector3(hx, y1, zc + hz))
	var ct := float(layout.COAMING_THICKNESS_M)
	var ch := float(layout.COAMING_HEIGHT_M)
	# Port, starboard and forward coamings. The aft end stays open.
	_slab(st, Vector3(-hx - ct, y1, zc - hz), Vector3(-hx, y1 + ch, zc + hz))
	_slab(st, Vector3(hx, y1, zc - hz), Vector3(hx + ct, y1 + ch, zc + hz))
	_slab(st, Vector3(-hx - ct, y1, zc - hz - ct), Vector3(hx + ct, y1 + ch, zc - hz))

func _mast(st: SurfaceTool, layout: Node3D) -> void:
	var segs := 8
	var y0 := float(layout.BRIDGEDECK_TOP_M)
	var y1 := y0 + float(layout.MAST_HEIGHT_M)
	var r0 := float(layout.MAST_THICKNESS_M) * 0.5
	var r1 := r0 * float(layout.MAST_HEAD_FRACTION)
	var z := float(layout.MAST_Z_M)
	var bot: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in segs:
		var a := TAU * float(i) / float(segs)
		bot.append(Vector3(cos(a) * r0, y0, z + sin(a) * r0))
		top.append(Vector3(cos(a) * r1, y1, z + sin(a) * r1))
	for i in segs:
		var j := (i + 1) % segs
		var mid := (bot[i] + bot[j] + top[j] + top[i]) * 0.25
		_quad_out(st, bot[i], bot[j], top[j], top[i], mid - Vector3(0, mid.y, z))
	var cap := Vector3(0, y1, z)
	for i in segs:
		var j := (i + 1) % segs
		_tri_out(st, cap, top[i], top[j], Vector3.UP)

func _helm(st: SurfaceTool, layout: Node3D) -> void:
	var helm := Vector3(0.0, float(layout.SOLE_TOP_M) + float(layout.HELM_ABOVE_SOLE_M), float(layout.COCKPIT_STATION_Z_M) - float(layout.HELM_FORWARD_OF_SEAT_M))
	var radius := float(layout.WHEEL_DIAMETER_M) * 0.5
	var inner := radius * float(layout.WHEEL_INNER_FRACTION)
	var hz := float(layout.WHEEL_THICKNESS_M) * 0.5
	var segs := 8
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		for side in [-1.0, 1.0]:
			var zoff := Vector3(0, 0, side * hz)
			var hint := Vector3(0, 0, side)
			_quad_out(st,
				helm + d0 * inner + zoff,
				helm + d0 * radius + zoff,
				helm + d1 * radius + zoff,
				helm + d1 * inner + zoff,
				hint)
		_quad_out(st,
			helm + d0 * radius + Vector3(0, 0, hz),
			helm + d0 * radius + Vector3(0, 0, -hz),
			helm + d1 * radius + Vector3(0, 0, -hz),
			helm + d1 * radius + Vector3(0, 0, hz),
			d0 + d1)
		_quad_out(st,
			helm + d0 * inner + Vector3(0, 0, -hz),
			helm + d0 * inner + Vector3(0, 0, hz),
			helm + d1 * inner + Vector3(0, 0, hz),
			helm + d1 * inner + Vector3(0, 0, -hz),
			-(d0 + d1))
	var ped_top := helm.y - radius
	var ped_bot := float(layout.SOLE_TOP_M)
	var ped_h := maxf(ped_top - ped_bot, 0.05)
	var ped_c := Vector3(helm.x, ped_bot + ped_h * 0.5, helm.z)
	var pw := float(layout.PEDESTAL_WIDTH_M)
	_slab(st, ped_c - Vector3(pw, ped_h, pw) * 0.5, ped_c + Vector3(pw, ped_h, pw) * 0.5)

func _fittings(layout: Node3D, sample: Dictionary) -> ArrayMesh:
	var st := _begin()
	var cx := float(sample["cx"])
	_fin_at(st, cx, float(layout.KEEL_STATION), float(layout.KEEL_CHORD_M), float(layout.KEEL_THICKNESS_M), float(layout.KEEL_TIP_FRACTION), layout)
	_fin_at(st, -cx, float(layout.KEEL_STATION), float(layout.KEEL_CHORD_M), float(layout.KEEL_THICKNESS_M), float(layout.KEEL_TIP_FRACTION), layout)
	_fin_at(st, cx, float(layout.RUDDER_STATION), float(layout.RUDDER_CHORD_M), float(layout.RUDDER_THICKNESS_M), float(layout.RUDDER_TIP_FRACTION), layout)
	_fin_at(st, -cx, float(layout.RUDDER_STATION), float(layout.RUDDER_CHORD_M), float(layout.RUDDER_THICKNESS_M), float(layout.RUDDER_TIP_FRACTION), layout)
	_trampolines(st, layout, sample)
	_window_band(st, layout)
	_panel(st, layout)
	_seat(st, layout)
	return _commit(st)

func _fin_at(st: SurfaceTool, cx: float, station: float, chord: float, thick: float, tip_frac: float, layout: Node3D) -> void:
	var y_keel := _keel_y(station, layout)
	var z := _z_at(station, 1.0, layout)
	var y0 := y_keel + float(layout.KEEL_ROOT_INSET_M)
	var y1 := -BoatSpec.DRAFT_M
	var ht := thick * 0.5
	var hb := ht * tip_frac
	var c0 := chord * 0.5
	var c1 := chord * 0.5 * tip_frac
	var top: Array[Vector3] = [
		Vector3(cx, y0, z - c0),
		Vector3(cx - ht, y0, z),
		Vector3(cx, y0, z + c0),
		Vector3(cx + ht, y0, z),
	]
	var bot: Array[Vector3] = [
		Vector3(cx, y1, z - c1),
		Vector3(cx - hb, y1, z),
		Vector3(cx, y1, z + c1),
		Vector3(cx + hb, y1, z),
	]
	for i in 4:
		var j := (i + 1) % 4
		var mid := (top[i] + top[j] + bot[j] + bot[i]) * 0.25
		var hint := mid - Vector3(cx, (y0 + y1) * 0.5, z)
		if hint.length_squared() < 0.000001:
			hint = Vector3.DOWN
		_quad_out(st, top[i], top[j], bot[j], bot[i], hint)
	var bc := Vector3(cx, y1, z)
	for i in 4:
		var j := (i + 1) % 4
		_tri_out(st, bc, bot[i], bot[j], Vector3.DOWN)

func _trampolines(st: SurfaceTool, layout: Node3D, sample: Dictionary) -> void:
	var loa := BoatSpec.LOA_M
	var z0 := -loa * 0.5 + float(layout.TRAMPOLINE_BOW_INSET_M)
	var half := loa * float(layout.BRIDGEDECK_LENGTH_FRACTION) * 0.5
	var z1 := float(layout.BRIDGEDECK_Z_M) - half - 0.05
	var gap := float(layout.TRAMPOLINE_CENTER_GAP_M) * 0.5
	var cols := 4
	var rows := 3
	for side in [-1.0, 1.0]:
		for iz in cols:
			for ix in rows:
				var za := lerpf(z0, z1, float(iz) / float(cols))
				var zb := lerpf(z0, z1, float(iz + 1) / float(cols))
				var xa0 := _tramp_x(layout, side, za, float(ix) / float(rows), gap)
				var xa1 := _tramp_x(layout, side, za, float(ix + 1) / float(rows), gap)
				var xb0 := _tramp_x(layout, side, zb, float(ix) / float(rows), gap)
				var xb1 := _tramp_x(layout, side, zb, float(ix + 1) / float(rows), gap)
				var sag := float(layout.TRAMPOLINE_SAG_M)
				var ya := _tramp_y(layout, float(ix) / float(rows), sag)
				var yb := _tramp_y(layout, float(ix + 1) / float(rows), sag)
				var a := Vector3(xa0, ya, za)
				var b := Vector3(xa1, yb, za)
				var c := Vector3(xb1, yb, zb)
				var d := Vector3(xb0, ya, zb)
				_quad_out(st, a, b, c, d, Vector3.UP)
				_quad_out(st, a, d, c, b, Vector3.DOWN)

func _tramp_x(layout: Node3D, side: float, z: float, u: float, gap: float) -> float:
	var loa := BoatSpec.LOA_M
	var t := clampf((z + loa * 0.5) / loa, 0.02, 0.98)
	var cx := (BoatSpec.BEAM_M - float(layout.HULL_WIDTH_M)) * 0.5
	var inner := cx - _half_breadth(t, layout)
	# u = 0 on the centerline gap, u = 1 on the hull.
	return side * lerpf(gap, inner, u)

func _tramp_y(layout: Node3D, u: float, sag: float) -> float:
	var edge := float(layout.BRIDGEDECK_TOP_M) - 0.03
	var belly := edge - sag
	# More sag away from both the centerline seam and the hull lacing.
	var w := sin(u * PI)
	return lerpf(edge, belly, w)

func _window_band(st: SurfaceTool, layout: Node3D) -> void:
	var hx := BoatSpec.BEAM_M * 0.5 - float(layout.CABIN_SIDE_INSET_M)
	var hz := BoatSpec.LOA_M * float(layout.CABIN_LENGTH_FRACTION) * 0.5
	var z_aft := float(layout.CABIN_Z_M) + hz
	var z_bow_bottom := float(layout.CABIN_Z_M) - hz
	var z_bow_top := z_bow_bottom + float(layout.COACHROOF_RAKE_M)
	var y0 := float(layout.BRIDGEDECK_TOP_M)
	var y1 := y0 + float(layout.CABIN_HEIGHT_M)
	var mid := y0 + float(layout.WINDOW_BAND_LIFT_M)
	var ya := mid - float(layout.WINDOW_BAND_HEIGHT_M) * 0.5
	var yb := mid + float(layout.WINDOW_BAND_HEIGHT_M) * 0.5
	var span := y1 - y0
	var za := z_bow_bottom + (z_bow_top - z_bow_bottom) * ((ya - y0) / span) - float(layout.WINDOW_BAND_PROUD_M)
	var zb := z_bow_bottom + (z_bow_top - z_bow_bottom) * ((yb - y0) / span) - float(layout.WINDOW_BAND_PROUD_M)
	var proud := float(layout.WINDOW_BAND_PROUD_M)
	_quad_out(st, Vector3(-hx, ya, za), Vector3(hx, ya, za), Vector3(hx, yb, zb), Vector3(-hx, yb, zb), Vector3(0, 0, -1))
	_quad_out(st,
		Vector3(-hx - proud, ya, za), Vector3(-hx - proud, yb, zb),
		Vector3(-hx - proud, yb, z_aft), Vector3(-hx - proud, ya, z_aft),
		Vector3(-1, 0, 0))
	_quad_out(st,
		Vector3(hx + proud, ya, za), Vector3(hx + proud, ya, z_aft),
		Vector3(hx + proud, yb, z_aft), Vector3(hx + proud, yb, zb),
		Vector3(1, 0, 0))

func _panel(st: SurfaceTool, layout: Node3D) -> void:
	var helm_y := float(layout.SOLE_TOP_M) + float(layout.HELM_ABOVE_SOLE_M)
	var helm_z := float(layout.COCKPIT_STATION_Z_M) - float(layout.HELM_FORWARD_OF_SEAT_M)
	var c := Vector3(0.0, helm_y + float(layout.INSTRUMENTS_ABOVE_HELM_M), helm_z)
	var h := Vector3(float(layout.PANEL_WIDTH_M), float(layout.PANEL_HEIGHT_M), float(layout.PANEL_THICKNESS_M)) * 0.5
	_slab(st, c - h, c + h)

func _seat(st: SurfaceTool, layout: Node3D) -> void:
	var top := float(layout.SOLE_TOP_M) + float(layout.SEAT_HEIGHT_M)
	var cushion_y := top - float(layout.SEAT_CUSHION_THICKNESS_M) * 0.5
	var c := Vector3(0.0, cushion_y, float(layout.COCKPIT_STATION_Z_M))
	var h := Vector3(float(layout.SEAT_WIDTH_M), float(layout.SEAT_CUSHION_THICKNESS_M), float(layout.SEAT_DEPTH_M)) * 0.5
	_slab(st, c - h, c + h)
	var leg_h := float(layout.SEAT_HEIGHT_M) - float(layout.SEAT_CUSHION_THICKNESS_M)
	var leg_y := float(layout.SOLE_TOP_M) + leg_h * 0.5
	var hx := float(layout.SEAT_WIDTH_M) * 0.5 - float(layout.LEG_THICKNESS_M) * 0.5
	var hz := float(layout.SEAT_DEPTH_M) * 0.5 - float(layout.LEG_THICKNESS_M) * 0.5
	var leg := Vector3(float(layout.LEG_THICKNESS_M), leg_h, float(layout.LEG_THICKNESS_M)) * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lc := Vector3(sx * hx, leg_y, float(layout.COCKPIT_STATION_Z_M) + sz * hz)
			_slab(st, lc - leg, lc + leg)

func _boom(layout: Node3D) -> ArrayMesh:
	var st := _begin()
	var length := float(layout.SAIL_FOOT_M)
	var r0 := float(layout.BOOM_THICKNESS_M) * 0.5
	var r1 := r0 * float(layout.BOOM_TIP_FRACTION)
	var segs := 6
	var z0 := 0.0
	var z1 := length
	var a_ring: Array[Vector3] = []
	var b_ring: Array[Vector3] = []
	for i in segs:
		var a := TAU * float(i) / float(segs)
		a_ring.append(Vector3(cos(a) * r0, sin(a) * r0, z0))
		b_ring.append(Vector3(cos(a) * r1, sin(a) * r1, z1))
	for i in segs:
		var j := (i + 1) % segs
		var mid := (a_ring[i] + a_ring[j] + b_ring[j] + b_ring[i]) * 0.25
		_quad_out(st, a_ring[i], a_ring[j], b_ring[j], b_ring[i], Vector3(mid.x, mid.y, 0))
	for i in segs:
		var j := (i + 1) % segs
		_tri_out(st, Vector3.ZERO, a_ring[j], a_ring[i], Vector3(0, 0, -1))
		_tri_out(st, Vector3(0, 0, z1), b_ring[i], b_ring[j], Vector3(0, 0, 1))
	return _commit(st)

func _sail(layout: Node3D) -> ArrayMesh:
	var st := _begin()
	var nu := 4
	var nv := 6
	var grid: Array = []
	for iv in nv + 1:
		var row: Array[Vector3] = []
		var v := float(iv) / float(nv)
		for iu in nu + 1:
			var u := float(iu) / float(nu)
			# Head stays on the luff. Foot runs aft. Camber is zero on the luff.
			var z := u * float(layout.SAIL_FOOT_M) * (1.0 - v)
			var y := v * float(layout.SAIL_LUFF_M)
			var x := sin(PI * u) * sin(PI * v) * float(layout.SAIL_CAMBER_M)
			row.append(Vector3(x, y, z))
		grid.append(row)
	for iv in nv:
		for iu in nu:
			var a: Vector3 = grid[iv][iu]
			var b: Vector3 = grid[iv][iu + 1]
			var c: Vector3 = grid[iv + 1][iu + 1]
			var d: Vector3 = grid[iv + 1][iu]
			_quad_out(st, a, b, c, d, Vector3.RIGHT)
	return _commit(st)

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
