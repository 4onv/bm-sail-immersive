class_name HudPanel
extends RefCounted
## PICO-42: always-visible strip text and the world-locked Credits panel.
## Text builders are pure and static, so the headless self-test can call them.
## Missing values print "n/a". Nothing is invented.
##
## Credits control: K (keyboard, handled in main.gd, not in the InputMap) or the
## left controller menu button (existing OpenXR action menu_button). One press
## opens the panel, the next press closes it: at most 1 interaction.

const PANEL_DISTANCE_M := 1.6
const PANEL_PIXEL_SIZE := 0.0016
const PANEL_FONT_SIZE := 88
const AUX_FONT_SIZE := 56
const PANEL_WIDTH_PX := 2600.0
const PANEL_PAD_M := 0.06

var is_open := false
var root: Node3D
var label: Label3D
var backing: MeshInstance3D
var aux: Label3D   # secondary HUD lines (heel, helm, key hint), head-locked above the mode label
var _boat: Node3D
var _cam: Camera3D

static func fmt(v: float, d := 1) -> String:
	return "n/a" if is_nan(v) or is_inf(v) else ("%." + str(d) + "f") % v

## d keys: mode_label, date, sim_s, tws, gust, wdir, hs, wvper, wvdir,
## speed_kn, progress_nm, leg_nm, sun_na, extra (PackedStringArray).
## Returns {mode, body, full}. mode is the mode label (n/a if empty).
static func strip(lang: String, d: Dictionary) -> Dictionary:
	var mode := str(d.get("mode_label", "")).strip_edges()
	if mode == "":
		mode = UiStrings.s("hud_no_mode", lang)
	var date := str(d.get("date", "")).strip_edges()
	if date == "":
		date = "n/a"
	var sim_s := float(d.get("sim_s", 0.0))
	var lines: PackedStringArray = []
	lines.append(UiStrings.s("hud_departure", lang) % [date, int(sim_s / 3600.0), int(fmod(sim_s, 3600.0) / 60.0)])
	lines.append(UiStrings.s("hud_wind", lang) % [
		fmt(float(d.get("tws", NAN))), fmt(float(d.get("gust", NAN))), fmt(float(d.get("wdir", NAN)), 0)])
	lines.append(SeaState.hud_line(lang, float(d.get("hs", NAN)), float(d.get("wvper", NAN)), float(d.get("wvdir", NAN))))
	lines.append(UiStrings.s("hud_speed", lang) % [
		fmt(float(d.get("speed_kn", NAN))), fmt(float(d.get("progress_nm", 0.0))), fmt(float(d.get("leg_nm", NAN)), 0)])
	if bool(d.get("sun_na", false)):
		lines.append(UiStrings.s("sun_na", lang))
	lines.append(UiStrings.s("hud_source", lang))
	var body := "\n".join(lines)
	var secondary: PackedStringArray = []
	for e in (d.get("extra", PackedStringArray()) as PackedStringArray):
		secondary.append(e)
	secondary.append(UiStrings.s("hud_hint_keys", lang))
	secondary.append(UiStrings.s("hud_hint_more", lang))
	var aux_text := "\n".join(secondary)
	return {"mode": mode, "body": body, "aux": aux_text, "full": mode + "\n" + body + "\n" + aux_text}

## Credits text. sun_na adds the Sun n/a line. Only wording that is already in
## docs/DATA_SOURCES.md, THIRD_PARTY_LICENSES, ASSETS.md and SkySun.
static func credits_text(lang: String, sun_na: bool) -> String:
	var lines: PackedStringArray = []
	lines.append(UiStrings.s("credits_title", lang))
	for k in UiStrings.CREDITS_KEYS:
		lines.append(UiStrings.s(k, lang))
	lines.append(UiStrings.sky_credit(lang))
	for k in UiStrings.CREDITS_TAIL_KEYS:
		lines.append(UiStrings.s(k, lang))
	if sun_na:
		lines.append(UiStrings.s("sun_na", lang))
	lines.append(UiStrings.s("credits_close", lang))
	return "\n".join(lines)

## Build the (hidden) panel under the boat, so it is locked to the cockpit.
func attach(boat: Node3D, cam: Camera3D) -> void:
	_boat = boat
	_cam = cam
	aux = Label3D.new()
	aux.name = "HudAux"
	aux.position = Vector3(0.0, 0.80, -1.5)
	aux.pixel_size = 0.0016
	aux.font_size = AUX_FONT_SIZE
	aux.outline_size = 12
	aux.modulate = Color(0.85, 0.9, 1.0)
	aux.no_depth_test = true
	aux.render_priority = 10
	cam.add_child(aux)
	root = Node3D.new()
	root.name = "CreditsPanel"
	root.visible = false
	boat.add_child(root)
	label = Label3D.new()
	label.pixel_size = PANEL_PIXEL_SIZE
	label.font_size = PANEL_FONT_SIZE
	label.outline_size = 10
	label.line_spacing = -14.0
	label.width = PANEL_WIDTH_PX
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.position.x = -0.5 * PANEL_WIDTH_PX * PANEL_PIXEL_SIZE   # left-aligned block, centred on the panel
	label.no_depth_test = true
	label.render_priority = 21
	root.add_child(label)
	backing = MeshInstance3D.new()
	var quad := QuadMesh.new()
	backing.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.0, 0.0, 0.0, 0.97)
	mat.no_depth_test = true
	mat.render_priority = 20
	backing.material_override = mat
	root.add_child(backing)

func set_text(text: String) -> void:
	if label == null:
		return
	label.text = text
	fit()

## Size the backing to the text. Label3D builds its mesh lazily, so main.gd
## calls this every frame while the panel is open (an empty AABB is skipped).
func fit() -> void:
	if label == null or backing == null:
		return
	var size_px := label.get_aabb().size
	if size_px.x <= 0.0 or size_px.y <= 0.0:
		return
	var w := size_px.x + 2.0 * PANEL_PAD_M
	var h := size_px.y + 2.0 * PANEL_PAD_M
	(backing.mesh as QuadMesh).size = Vector2(w, h)
	var c := label.get_aabb().get_center()
	backing.position = Vector3(label.position.x + c.x, label.position.y + c.y, -0.01)

## Open in front of the head, on the boat's forward axis (-Z), and stay there.
func set_open(value: bool) -> void:
	if root == null:
		return
	if value and not is_open and _cam != null and _boat != null and _cam.is_inside_tree():
		var eye := _cam.global_position
		root.position = _boat.to_local(eye - _boat.global_transform.basis.z * PANEL_DISTANCE_M)
		root.rotation = Vector3.ZERO
	is_open = value
	root.visible = value

func set_aux(text: String) -> void:
	if aux != null:
		aux.text = text

func toggle() -> void:
	set_open(not is_open)
