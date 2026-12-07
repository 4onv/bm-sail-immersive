extends Node
## OpenXR session boot. Child of the main scene, not an autoload.
## Godot's "A better XR start script" allows this script on a child node.
## The headless self-test calls start() without building the ocean.
##
## Seated origin: project setting xr/openxr/reference_space = 0 (Local).
## OpenXR Settings maps Local to a head origin, which OpenXRInterface
## reports as play area XR_PLAY_AREA_SITTING. The helm XROrigin3D stays
## at its existing position (0, 1.25, 3.6). The 1.25 m height is an
## existing design value, not a measurement. Local space puts the tracked
## head on that node. Do not call XRServer.center_on_hmd for Local:
## pose_recentered is the runtime moving XRCamera3D onto the origin.
##
## No runtime: do not set Viewport.use_xr. Log "bmsail-xr: fallback desktop".

const MAX_REFRESH_HZ := 90.0
const FALLBACK_LINE := "fallback desktop"

var xr_interface: OpenXRInterface
var xr_is_focussed := false
var fell_back := false
var logged_lines: PackedStringArray = []

func _ready() -> void:
	# Must still run while the tree is paused, so focus gained can unpause.
	process_mode = Node.PROCESS_MODE_ALWAYS

func start() -> bool:
	var found := XRServer.find_interface("OpenXR")
	var interface_name := "n/a"
	var initialized := false
	if found != null:
		interface_name = "OpenXR"
		var init_ok := found.is_initialized() or found.initialize()
		xr_interface = found as OpenXRInterface
		initialized = init_ok and xr_interface != null
	_log("interface=%s initialize=%s" % [interface_name, "true" if initialized else "false"])
	if not initialized:
		_log("runtime=n/a")
		_log("refresh_rate=n/a")
		_log("reference_space=n/a")
		_log(FALLBACK_LINE)
		fell_back = true
		return false

	var vp := get_viewport()
	vp.use_xr = true
	# OpenXR does its own frame timing. The start script turns vsync off.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	xr_interface.session_begun.connect(_on_session_begun)
	xr_interface.session_visible.connect(_on_session_visible)
	xr_interface.session_focussed.connect(_on_session_focussed)
	xr_interface.session_stopping.connect(_on_session_stopping)
	xr_interface.pose_recentered.connect(_on_pose_recentered)

	_log("runtime=%s" % _runtime_name())
	_log("refresh_rate=%s" % _hz(xr_interface.get_display_refresh_rate()))
	_log("reference_space=%s" % _reference_space_label())
	return true

## yes / no / n/a for the performance line. n/a until start() has run.
func xr_active_text() -> String:
	if fell_back:
		return "no"
	if xr_interface == null:
		return "n/a"
	if not xr_interface.is_initialized():
		return "no"
	return "yes"

## Display refresh rate, or n/a when the interface is absent or the rate is not positive.
func refresh_hz_text() -> String:
	if xr_interface == null:
		return "n/a"
	return _hz(xr_interface.get_display_refresh_rate())

func _on_session_begun() -> void:
	_log("session_begun")
	# Rates are reliable once the session has begun.
	_log("refresh_rate=%s" % _hz(xr_interface.get_display_refresh_rate()))
	_request_refresh()
	_log("reference_space=%s" % _reference_space_label())

func _on_session_visible() -> void:
	_log("session_visible")
	# First visible state is startup. A later one means the headset lost focus.
	if xr_is_focussed:
		xr_is_focussed = false
		get_tree().paused = true

func _on_session_focussed() -> void:
	_log("session_focussed")
	xr_is_focussed = true
	get_tree().paused = false

func _on_session_stopping() -> void:
	_log("session_stopping")

func _on_pose_recentered() -> void:
	_log("pose_recentered")
	# Local / XR_PLAY_AREA_SITTING: the runtime recenters the camera onto
	# the origin. center_on_hmd is for Stage, and the settings page says
	# not to call it for Local. No extra offset is applied.

func _request_refresh() -> void:
	var available: Array = xr_interface.get_available_display_refresh_rates()
	var best := -1.0
	for rate in available:
		var hz := float(rate)
		if is_finite(hz) and hz <= MAX_REFRESH_HZ and hz > best:
			best = hz
	if available.is_empty() or best < 0.0:
		_log("refresh_rate_requested=n/a")
		return
	xr_interface.display_refresh_rate = best
	_log("refresh_rate_requested=%s" % _hz(best))

func _runtime_name() -> String:
	var info: Dictionary = xr_interface.get_system_info()
	var text := str(info.get("XRRuntimeName", "")).strip_edges()
	if text.is_empty():
		return "n/a"
	return text

func _reference_space_label() -> String:
	match xr_interface.get_play_area_mode():
		XRInterface.XR_PLAY_AREA_3DOF:
			return "XR_PLAY_AREA_3DOF"
		XRInterface.XR_PLAY_AREA_SITTING:
			return "XR_PLAY_AREA_SITTING"
		XRInterface.XR_PLAY_AREA_ROOMSCALE:
			return "XR_PLAY_AREA_ROOMSCALE"
		XRInterface.XR_PLAY_AREA_STAGE:
			return "XR_PLAY_AREA_STAGE"
		XRInterface.XR_PLAY_AREA_CUSTOM:
			return "XR_PLAY_AREA_CUSTOM"
		_:
			return "n/a"

func _hz(value: float) -> String:
	if not is_finite(value) or value <= 0.0:
		return "n/a"
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%g" % value

func _log(message: String) -> void:
	var line := "bmsail-xr: " + message
	logged_lines.append(line)
	print(line)
