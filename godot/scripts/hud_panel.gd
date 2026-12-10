class_name HudPanel
extends RefCounted
## PICO-42: always-visible strip text and the world-locked Credits panel.
## Text builders are pure and static, so the headless self-test can call them.
## Missing values print "n/a". Nothing is invented.
##
## Credits control: K (keyboard, handled in main.gd, not in the InputMap) or the
## left controller menu button (existing OpenXR action menu_button). One press
## opens the panel, the next press closes it: at most 1 interaction.

const PANEL_DISTANCE_M := 1.5
const PANEL_PIXEL_SIZE := 0.0016
const PANEL_FONT_SIZE := 88
const AUX_FONT_SIZE := 88
const AUX_TOP_M := 1.14   # top of the secondary block, m above the camera axis
const BANNER_FONT_SIZE := 80
const BANNER_PIXEL_SIZE := 0.0018
const STRIP_FONT_SIZE := 88
const STRIP_PIXEL_SIZE := 0.0016
const LINE_SPACING_PX := -22.0
const CREDITS_LINE_SPACING_PX := -30.0   # tighter than the HUD (-22): the waves credit wraps, and the FR panel must stay inside the view
const GAP_M := 0.035
const BANNER_WRAP_PX := 2150.0   # font px; about 1800 screen px at 1080p

const PANEL_WIDTH_PX := 2440.0
# PICO-42b fix: 0.06 m of padding put the backing about 23 px from the left edge.
# 0.015 m keeps the backing >= 40 px inside the frame on every side.
const PANEL_PAD_M := 0.015
# Horizontal glyph spacing of the Credits text, in font px. -5 px (about 11 %
# tighter) pulls the short continuation lines ("Haven, CC0.", "(ASSETS.md)")
# back onto the line above, so the FR panel loses 2 rendered lines. Cap height
# is unchanged (spacing is horizontal only).
const CREDITS_GLYPH_SPACING := -5

var is_open := false
var root: Node3D
var label: Label3D
var sun_label: Label3D   # "Sun: n/a" moved to the top-right of the title row, so it adds no line
var backing: MeshInstance3D
var credits_font: FontVariation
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
	aux.position = Vector3(0.0, AUX_TOP_M, -1.5)
	aux.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	aux.line_spacing = LINE_SPACING_PX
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
	label.line_spacing = CREDITS_LINE_SPACING_PX
	label.width = PANEL_WIDTH_PX
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.position.x = -0.5 * PANEL_WIDTH_PX * PANEL_PIXEL_SIZE   # left-aligned block, centred on the panel
	label.no_depth_test = true
	label.render_priority = 21
	credits_font = FontVariation.new()
	credits_font.base_font = ThemeDB.fallback_font
	credits_font.spacing_glyph = CREDITS_GLYPH_SPACING
	label.font = credits_font
	root.add_child(label)
	sun_label = Label3D.new()
	sun_label.name = "CreditsSunNA"
	sun_label.pixel_size = PANEL_PIXEL_SIZE
	sun_label.font_size = PANEL_FONT_SIZE
	sun_label.outline_size = 10
	sun_label.font = credits_font
	sun_label.width = PANEL_WIDTH_PX
	sun_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sun_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sun_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# Right-aligned Label3D: the text ends at the node position, so put the node
	# on the right edge of the text block.
	sun_label.position.x = 0.5 * PANEL_WIDTH_PX * PANEL_PIXEL_SIZE
	sun_label.no_depth_test = true
	sun_label.render_priority = 21
	sun_label.visible = false
	root.add_child(sun_label)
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

## The "Sun: n/a" / "Soleil : n/a" line is taken out of the vertical stack and
## drawn at the right end of the title row, so it costs no extra line.
func set_text(text: String) -> void:
	if label == null:
		return
	var body := text
	var sun := ""
	for lang in ["en", "fr"]:
		var s := UiStrings.s("sun_na", lang)
		if s != "" and body.contains("\n" + s + "\n"):
			sun = s
			body = body.replace("\n" + s + "\n", "\n")
	label.text = body
	if sun_label != null:
		sun_label.text = sun
		sun_label.visible = sun != ""
	fit()

## Size the backing to the text. Label3D builds its mesh lazily, so main.gd
## calls this every frame while the panel is open (an empty AABB is skipped).
func fit() -> void:
	if label == null or backing == null:
		return
	var box := label.get_aabb()
	if box.size.x <= 0.0 or box.size.y <= 0.0:
		return
	# Label3D centres the text block using the unadjusted line height, so a negative
	# line_spacing moves the drawn block up by half of |line_spacing| (measured:
	# +0.024 m for -30 font px, +0.0176 m for -22). Cancel it so the backing is
	# centred on the view and the top and bottom margins are equal.
	label.position.y = 0.5 * CREDITS_LINE_SPACING_PX * PANEL_PIXEL_SIZE
	box.position += Vector3(label.position.x, label.position.y, 0.0)
	if sun_label != null and sun_label.visible:
		# Top of the title row: a top-aligned Label3D starts at its node position,
		# so put the node on the top edge of the main text block.
		sun_label.position.y = box.position.y + box.size.y
		var sb := sun_label.get_aabb()
		if sb.size.x > 0.0 and sb.size.y > 0.0:
			sb.position += Vector3(sun_label.position.x, sun_label.position.y, 0.0)
			box = box.merge(sb)
	var w := box.size.x + 2.0 * PANEL_PAD_M
	var h := box.size.y + 2.0 * PANEL_PAD_M
	(backing.mesh as QuadMesh).size = Vector2(w, h)
	var c := box.get_center()
	backing.position = Vector3(c.x, c.y, -0.01)

## Open in front of the head, on the boat's forward axis (-Z), and stay there.
func set_open(value: bool) -> void:
	if root == null:
		return
	if value and not is_open and _cam != null and _boat != null and _cam.is_inside_tree():
		place_credits()
	is_open = value
	root.visible = value

func set_aux(text: String) -> void:
	if aux != null:
		aux.text = text

func toggle() -> void:
	set_open(not is_open)

## Credits panel: at the eye's position, same orientation as the camera (square to
## the view), PANEL_DISTANCE_M ahead along the camera's forward axis. It is a
## child of the boat, so it is world-locked: it stays where it opened and turns
## with the boat.
func place_credits() -> void:
	if root == null or _cam == null or _boat == null or not _cam.is_inside_tree():
		return
	var fwd := -_cam.global_transform.basis.z
	var target := Transform3D(_cam.global_transform.basis.orthonormalized(), _cam.global_position + fwd * PANEL_DISTANCE_M)
	root.transform = _boat.global_transform.affine_inverse() * target

## Stack the secondary block, the banner and the strip from the top of the view.
## Each block's height comes from its Label3D, so a longer banner (a long mode
## label) or an extra strip line (Sun: n/a) pushes the blocks below it down
## instead of overlapping them.
func layout(banner: Label3D, hud: Label3D) -> void:
	var z := -1.5
	var y := AUX_TOP_M
	if aux != null:
		aux.position = Vector3(0.0, y, z)
		y -= text_height_m(aux) + GAP_M
	if banner != null:
		banner.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		banner.position = Vector3(0.0, y, z)
		y -= text_height_m(banner) + GAP_M
	if hud != null:
		hud.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		hud.position = Vector3(0.0, y, z)

static func text_height_m(l: Label3D) -> float:
	if l == null or l.text == "":
		return 0.0
	var h := l.get_aabb().size.y
	if h > 0.0:
		return h
	return float(l.text.split("\n").size()) * float(l.font_size) * l.pixel_size

