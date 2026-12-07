class_name Boat
extends Node3D
## Home-made generic cruising catamaran, built from primitives (CC0, see ASSETS.md).
## Two slender hulls, a low bridgedeck and a plain cabin box, one mast, boom and
## a triangular mainsail. -Z is the bow. The helm position is ~3 m aft of centre.

var sail: MeshInstance3D
var _boom: Node3D

func _mat(c: Color, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _add(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _ready() -> void:
	var white := _mat(Color(0.93, 0.94, 0.95))
	var grey := _mat(Color(0.55, 0.58, 0.62))
	var teak := _mat(Color(0.55, 0.40, 0.25))
	var hull_len := BoatSpec.LOA_M
	var hull_sep := (BoatSpec.BEAM_M - 1.3) / 2.0
	for sx in [-1.0, 1.0]:
		var cap := CapsuleMesh.new()
		cap.radius = 0.62
		cap.height = hull_len
		cap.radial_segments = 16
		cap.rings = 4
		_add(cap, Vector3(sx * hull_sep, 0.15, 0.0), white, Vector3(90, 0, 0))
	# bridgedeck
	var deck := BoxMesh.new()
	deck.size = Vector3(BoatSpec.BEAM_M - 0.6, 0.25, hull_len * 0.62)
	_add(deck, Vector3(0, 1.05, 0.4), grey)
	# cabin (plain box, deliberately NOT a copy of any builder's coachroof)
	var cabin := BoxMesh.new()
	cabin.size = Vector3(BoatSpec.BEAM_M - 2.0, 1.0, hull_len * 0.34)
	_add(cabin, Vector3(0, 1.8, -1.2), white)
	# cockpit floor (teak colour) aft
	var cp := BoxMesh.new()
	cp.size = Vector3(BoatSpec.BEAM_M - 2.2, 0.05, 3.6)
	_add(cp, Vector3(0, 1.2, 3.6), teak)
	# mast, boom, sail
	var mast := CylinderMesh.new()
	mast.top_radius = 0.07
	mast.bottom_radius = 0.1
	mast.height = 18.0
	_add(mast, Vector3(0, 10.0, -1.4), grey)
	_boom = Node3D.new()
	_boom.position = Vector3(0, 3.0, -1.4)
	add_child(_boom)
	var boom := CylinderMesh.new()
	boom.top_radius = 0.06
	boom.bottom_radius = 0.06
	boom.height = 6.0
	_add(boom, Vector3(0, 0, 3.0), grey, Vector3(90, 0, 0), _boom)
	sail = _add(_sail_mesh(), Vector3.ZERO, _mat(Color(0.97, 0.97, 0.94), 0.9), Vector3.ZERO, _boom)
	sail.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED

func _sail_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head := Vector3(0, 15.0, 0)
	var tack := Vector3(0, 0, 0)
	var clew := Vector3(0, 0, 6.0)
	for v in [tack, head, clew]:
		st.set_normal(Vector3.RIGHT)
		st.add_vertex(v)
	return st.commit()

## Trim: boom angle (deg) from the centreline, sign by tack. 0 = in, 90 = fully out.
func set_trim(twa_deg: float, wind_from_port: bool) -> void:
	var out := clampf(absf(twa_deg) * 0.55, 8.0, 88.0)
	_boom.rotation_degrees.y = out if wind_from_port else -out
