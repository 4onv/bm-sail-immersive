class_name OceanSurface
extends MeshInstance3D
## Home-made ocean surface (PICO-23): one graded grid mesh plus the
## home-made shader `res://shaders/ocean.gdshader`.
##
## Visual only. Nothing here feeds boat motion, speed, heel or the HUD.
## Amplitude, period and direction come from `SeaState.resolve` (baked data).
## An absent sea is drawn flat with foam off. No default height, period or
## direction is ever substituted.
##
## LOD: a single grid whose cell size grows with distance from the centre
## (dense near the boat, coarse towards the edge). One surface, so the ocean
## costs one draw call. A single tensor-product grid has no T-junctions, so
## the displaced surface has no cracks between the near and far parts.

const SHADER_PATH := "res://shaders/ocean.gdshader"

## ASSUMED (rendering choice, not data): total side of the ocean square, metres.
## Kept equal to the previous 400 m PlaneMesh so the covered area is unchanged.
const SIZE_M := 400.0
## ASSUMED (rendering choice): cell size in the dense centre, metres. Equal to
## the follow snap below and close to the previous 400 / 161 = 2.48 m spacing,
## so the area around the boat keeps its previous resolution.
const NEAR_CELL_M := 2.5
## ASSUMED (rendering choice): half-side of the dense centre, metres.
const NEAR_HALF_M := 60.0
## ASSUMED (rendering choice): cell size reached at the edge, metres.
const FAR_CELL_M := 10.0
## Follow snap, metres (same value main.gd used before this change).
const SNAP_M := 2.5

## Previous mesh, kept only to log the "before" cost in the self-test.
const LEGACY_SIZE_M := 400.0
const LEGACY_SUBDIVIDE := 160

var mat: ShaderMaterial

func _init() -> void:
	name = "Ocean"
	mesh = OceanSurface.build_mesh()
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	material_override = mat
	# Shadows from a wavy plane are not needed on Mobile; saves a pass.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apply_sea(SeaState.resolve(NAN, NAN, NAN), 0.0)

## Grid line positions along one axis, symmetric around 0, from -SIZE_M/2 to
## +SIZE_M/2. Cells are NEAR_CELL_M wide up to NEAR_HALF_M, then grow
## linearly towards FAR_CELL_M at the edge.
static func axis_lines() -> PackedFloat32Array:
	var half := SIZE_M * 0.5
	var pos: Array[float] = [0.0]
	var x := 0.0
	while x < half - 0.001:
		var step := NEAR_CELL_M
		if x >= NEAR_HALF_M:
			var t := clampf((x - NEAR_HALF_M) / (half - NEAR_HALF_M), 0.0, 1.0)
			step = lerpf(NEAR_CELL_M, FAR_CELL_M, t)
		x = minf(x + step, half)
		# Do not leave a sliver cell at the edge.
		if half - x < NEAR_CELL_M * 0.5:
			x = half
		pos.append(x)
	var out := PackedFloat32Array()
	for i in range(pos.size() - 1, 0, -1):
		out.append(-pos[i])
	for p in pos:
		out.append(p)
	return out

static func build_mesh() -> ArrayMesh:
	var lines := OceanSurface.axis_lines()
	var n := lines.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	normals.resize(n * n)
	uvs.resize(n * n)
	var half := SIZE_M * 0.5
	for j in n:
		for i in n:
			var k := j * n + i
			verts[k] = Vector3(lines[i], 0.0, lines[j])
			normals[k] = Vector3.UP
			uvs[k] = Vector2((lines[i] + half) / SIZE_M, (lines[j] + half) / SIZE_M)
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var w := 0
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			# Clockwise seen from above (Godot front faces, same as PlaneMesh).
			idx[w] = a; idx[w + 1] = b; idx[w + 2] = c
			idx[w + 3] = b; idx[w + 4] = d; idx[w + 5] = c
			w += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

## The previous ocean mesh (400 m PlaneMesh, 160 x 160 subdivisions).
## Used only by the self-test to log the triangle count before PICO-23.
static func legacy_mesh() -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(LEGACY_SIZE_M, LEGACY_SIZE_M)
	pm.subdivide_width = LEGACY_SUBDIVIDE
	pm.subdivide_depth = LEGACY_SUBDIVIDE
	return pm

## Shader uniforms from a `SeaState.resolve` dictionary. Pure, no data invented.
## Absent sea: hs 0 and foam 0 (flat, no foam). A finite baked height is
## passed through unchanged. Non-finite values become the neutral 0
## placeholder so the uniforms stay finite; with hs 0 nothing is drawn.
static func uniforms_for(sea: Dictionary) -> Dictionary:
	var absent := bool(sea.get("absent", true))
	var hs := float(sea.get("hs", NAN))
	var per := float(sea.get("per", NAN))
	var dir := float(sea.get("dir", NAN))
	if absent or not is_finite(hs) or hs < 0.0:
		hs = 0.0
	if not is_finite(per):
		per = 0.0
	if not is_finite(dir):
		dir = 0.0
	var foam := 0.0 if (absent or hs <= 0.0) else 1.0
	return {"hs": hs, "wave_period": per, "wave_dir_deg": dir, "foam_enabled": foam}

func apply_sea(sea: Dictionary, scene_time_s: float) -> void:
	var u := OceanSurface.uniforms_for(sea)
	for key in u:
		mat.set_shader_parameter(key, u[key])
	mat.set_shader_parameter("travel_time", scene_time_s if is_finite(scene_time_s) else 0.0)

## Keep the grid centred on the boat, snapped so vertices do not swim.
func follow(target: Vector3) -> void:
	position = Vector3(snappedf(target.x, SNAP_M), 0.0, snappedf(target.z, SNAP_M))

## Triangles over every surface (index count / 3).
static func triangle_count(m: Mesh) -> int:
	var tris := 0
	for s in m.get_surface_count():
		var arrays: Array = m.surface_get_arrays(s)
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			tris += (idx as PackedInt32Array).size() / 3
		else:
			tris += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tris
