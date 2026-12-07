extends Node
## One bmsail-perf: line per wall-clock window (default 5 s).
## avg_fps is frames in the window divided by Time.get_ticks_usec() elapsed.
## Frame times are the per-frame _process deltas. The engine framerate
## accessor is not read. A value that cannot be read is the token n/a, never 0.
##
## window_s is the test flag: the self-test shortens it. Production leaves 5.
##
## Debug builds only: a small Label3D (not a 2D Control). Hidden until
## Shift+F3, or menu_button and select_button together on one controller.
## Release exports skip that node because OS.is_debug_build() is false.
## EN and FR are both on the label. A single-language catalogue is PICO-42.

const PREFIX := "bmsail-perf:"
const DEFAULT_WINDOW_S := 5.0

var window_s := DEFAULT_WINDOW_S
var logged_lines: PackedStringArray = []
var last_elapsed_s := 0.0

var _window_start_usec := 0
var _deltas := PackedFloat64Array()
var _draw_text := "n/a"
var _prim_text := "n/a"
var _overlay: Label3D
var _fields := {
	"window_s": "n/a",
	"frames": "n/a",
	"avg_fps": "n/a",
	"avg_frame_ms": "n/a",
	"p95_frame_ms": "n/a",
	"max_frame_ms": "n/a",
	"draw_calls": "n/a",
	"primitives": "n/a",
	"static_memory_bytes": "n/a",
	"xr_active": "n/a",
	"refresh_hz": "n/a",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_window_start_usec = Time.get_ticks_usec()
	if not OS.is_debug_build():
		return
	_attach_debug_overlay()
	if get_parent() != null:
		_connect_tree(get_parent())

func _process(delta: float) -> void:
	note_frame(delta)

## Record one frame delta and emit when the wall-clock window has elapsed.
func note_frame(delta: float) -> void:
	if is_finite(delta) and delta > 0.0:
		_deltas.append(delta)
		_sample_rendering()
	_maybe_emit()

func _elapsed_s() -> float:
	var now := Time.get_ticks_usec()
	var span := now - _window_start_usec
	if span < 0:
		return NAN
	return float(span) / 1000000.0

func _maybe_emit() -> void:
	var elapsed := _elapsed_s()
	if not is_finite(elapsed) or elapsed < window_s:
		return
	_emit(elapsed)
	_deltas = PackedFloat64Array()
	_draw_text = "n/a"
	_prim_text = "n/a"
	_window_start_usec = Time.get_ticks_usec()

func _emit(elapsed: float) -> void:
	last_elapsed_s = elapsed
	var frames := _deltas.size()
	var avg_fps := NAN
	var avg_ms := NAN
	var p95_ms := NAN
	var max_ms := NAN
	if frames > 0:
		var sum_ms := 0.0
		var peak_ms := -1.0
		for d in _deltas:
			var ms := float(d) * 1000.0
			sum_ms += ms
			if ms > peak_ms:
				peak_ms = ms
		avg_ms = sum_ms / float(frames)
		max_ms = peak_ms
		p95_ms = _p95_ms(_deltas)
		if elapsed > 0.0:
			avg_fps = float(frames) / elapsed
	var window_text := _fmt3(elapsed)
	var fps_text := _fmt3(avg_fps)
	if window_text == "n/a":
		fps_text = "n/a"
	var xr := _xr_fields()
	_fields = {
		"window_s": window_text,
		"frames": str(frames),
		"avg_fps": fps_text,
		"avg_frame_ms": _fmt3(avg_ms),
		"p95_frame_ms": _fmt3(p95_ms),
		"max_frame_ms": _fmt3(max_ms),
		"draw_calls": _draw_text,
		"primitives": _prim_text,
		"static_memory_bytes": _static_memory_text(),
		"xr_active": xr[0],
		"refresh_hz": xr[1],
	}
	var parts: PackedStringArray = []
	for key in ["window_s", "frames", "avg_fps", "avg_frame_ms", "p95_frame_ms", "max_frame_ms", "draw_calls", "primitives", "static_memory_bytes", "xr_active", "refresh_hz"]:
		parts.append(key + "=" + str(_fields[key]))
	var line := PREFIX + " " + " ".join(parts)
	logged_lines.append(line)
	print(line)
	if _overlay != null:
		_overlay.text = _overlay_text()

## Nearest rank on the ascending frame times. rank = ceil(0.95 * n), 1-based.
func _p95_ms(deltas: PackedFloat64Array) -> float:
	var n := deltas.size()
	if n == 0:
		return NAN
	var sorted := deltas.duplicate()
	sorted.sort()
	var rank := int(ceil(0.95 * float(n)))
	rank = clampi(rank, 1, n)
	return float(sorted[rank - 1]) * 1000.0

func _fmt3(value: float) -> String:
	if not is_finite(value) or value < 0.0:
		return "n/a"
	var text := "%.3f" % value
	# A printed 0.000 would be a rounded-away or missing reading.
	if text == "0.000" or text == "-0.000":
		return "n/a"
	return text

func _sample_rendering() -> void:
	# Headless DisplayServer returns dummy values. get_rendering_info returns
	# 0 until at least 2 frames have been rendered, and get_frames_drawn is
	# 0 for the whole headless run. Both cases are unreadable.
	if DisplayServer.get_name() == "headless" or Engine.get_frames_drawn() < 2:
		_draw_text = "n/a"
		_prim_text = "n/a"
		return
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	_draw_text = str(draws) if draws >= 0 else "n/a"
	_prim_text = str(prims) if prims >= 0 else "n/a"

func _static_memory_text() -> String:
	# The method only works in debug builds. A non-positive return is not a reading.
	if not OS.is_debug_build():
		return "n/a"
	var n := OS.get_static_memory_usage()
	if n <= 0:
		return "n/a"
	return str(n)

func _xr_fields() -> PackedStringArray:
	var boot := _find_boot()
	if boot == null or not boot.has_method("xr_active_text") or not boot.has_method("refresh_hz_text"):
		return PackedStringArray(["n/a", "n/a"])
	return PackedStringArray([str(boot.xr_active_text()), str(boot.refresh_hz_text())])

func _find_boot() -> Node:
	var parent := get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("XRBoot")

func _attach_debug_overlay() -> void:
	if not OS.is_debug_build():
		return
	var cam := _find_camera(get_parent())
	if cam == null:
		return
	_overlay = Label3D.new()
	_overlay.name = "PerfOverlay"
	_overlay.visible = false
	_overlay.position = Vector3(-0.82, 0.18, -1.55)
	_overlay.pixel_size = 0.0008
	_overlay.font_size = 22
	_overlay.outline_size = 6
	_overlay.modulate = Color(0.85, 1.0, 0.85)
	_overlay.no_depth_test = true
	_overlay.render_priority = 11
	_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_overlay.text = _overlay_text()
	cam.add_child(_overlay)

func _find_camera(node: Node) -> Camera3D:
	if node == null:
		return null
	if node is Camera3D:
		return node as Camera3D
	for child in node.get_children():
		var found := _find_camera(child)
		if found != null:
			return found
	return null

func _overlay_text() -> String:
	var fps := str(_fields["avg_fps"])
	var xr := str(_fields["xr_active"])
	var xr_fr := "oui" if xr == "yes" else ("non" if xr == "no" else "n/a")
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Perf (debug) / Perf (débogage)")
	lines.append("FPS %s / images/s %s" % [fps, fps])
	lines.append("frame ms avg %s p95 %s max %s" % [_fields["avg_frame_ms"], _fields["p95_frame_ms"], _fields["max_frame_ms"]])
	lines.append("draw %s / primitives %s" % [_fields["draw_calls"], _fields["primitives"]])
	lines.append("XR %s / RV %s" % [xr, xr_fr])
	lines.append("refresh %s Hz / rafraîchissement %s Hz" % [_fields["refresh_hz"], _fields["refresh_hz"]])
	lines.append("Shift+F3 · menu+select")
	lines.append("EN+FR until PICO-42")
	return "\n".join(lines)

func _connect_tree(node: Node) -> void:
	if node != self and node is XRController3D and not node.has_meta(&"bmsail_perf_overlay"):
		node.set_meta(&"bmsail_perf_overlay", true)
		var controller := node as XRController3D
		controller.button_pressed.connect(_on_xr_down.bind(controller))
		controller.button_released.connect(_on_xr_up.bind(controller))
	for child in node.get_children():
		_connect_tree(child)

func _on_xr_down(action_name: String, controller: XRController3D) -> void:
	_set_held(controller, action_name, true)
	var held: Dictionary = _held(controller)
	if bool(held.get("menu_button", false)) and bool(held.get("select_button", false)):
		_toggle_overlay()

func _on_xr_up(action_name: String, controller: XRController3D) -> void:
	_set_held(controller, action_name, false)

func _held(controller: XRController3D) -> Dictionary:
	if not controller.has_meta(&"bmsail_perf_held"):
		return {}
	var raw = controller.get_meta(&"bmsail_perf_held")
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return raw

func _set_held(controller: XRController3D, action_name: String, down: bool) -> void:
	var held := _held(controller)
	held[action_name] = down
	controller.set_meta(&"bmsail_perf_held", held)

func _toggle_overlay() -> void:
	if _overlay == null:
		return
	_overlay.visible = not _overlay.visible

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or _overlay == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F3 and key.shift_pressed:
			_toggle_overlay()
			get_viewport().set_input_as_handled()
