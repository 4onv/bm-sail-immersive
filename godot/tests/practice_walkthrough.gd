extends SceneTree
## Run with --headless --path godot --script tests/practice_walkthrough.gd
var issues: Array[String] = []

func _initialize() -> void:
	call_deferred("walk")

func check(value: bool, detail: String) -> void:
	if not value:
		issues.append(detail)
		printerr("FAIL ",detail)

func walk() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var menu = main.practice
	var scratch := "user://qa-%s-" % str(Time.get_ticks_usec())
	menu.journal.storage_path = scratch + "log.cfg"
	menu.courses.storage_path = scratch + "courses.cfg"
	menu.journal.runs.clear()
	menu.journal.marks.clear()
	menu.courses.progress.clear()
	menu.courses.graduated.clear()
	check(main.store.data.has("samples"), "shipped bake loads")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_G
	main._unhandled_input(key)
	check(menu.opened and main.paused, "keyboard opens cockpit menu and pauses voyage")
	menu.show_page("exercises")
	menu.show_page("exercise")
	menu.begin()
	check(menu.run.active and not main.paused and not menu.opened, "start returns to live helm")
	var h := float(menu.run.baseline_heading)
	var frame := {"heading": wrapf(h-16,0,360), "course":h, "twa":80, "sheet":18, "target":18}
	for i in range(5):
		menu.tick(1.0,frame)
	check(menu.opened and menu.page == "run", "completion opens debrief")
	check(menu.journal.runs[0].outcome == "complete", "hold scored")
	menu.show_page("home")
	menu.cursor = 1
	menu.activate()
	check(menu.page == "weather", "weather accessible from home")
	menu.browse.next_station(1)
	menu.browse.next_hour(4)
	menu.browse.next_metric()
	check(menu.browse.seek_peak(), "find a peak in shipped bake")
	menu.render()
	check(menu.label.text.contains("nm"), "selected station shown")
	var point: Dictionary = menu.context_now()
	point.seconds = 6 * 3600.0
	point.nm = 30.0
	menu.recall(point)
	check(main.paused and main.sim_s == 21600.0 and main.progress_nm == 30.0, "resume selected clip paused")
	main._toggle_credits()
	main._on_xr_button("primary_click","right_hand")
	check(menu.opened and not main.hud_panel.is_open, "controller opens practice through credits")
	main._on_xr_button("ax_button","right_hand")
	check(menu.cursor == 1, "controller navigation")
	main._on_xr_button("grip_click","right_hand")
	check(not menu.opened, "controller closes practice")
	menu.toggle()
	check(main.cam.is_position_in_frustum(menu.global_position), "panel opens in view")
	check(menu.transport.set_clip(main.store.path, "Test passage", 0, 1, 2, 48), "configure passage")
	menu.play_clip()
	check(not main.paused and not menu.opened and menu.transport.playing, "start passage in cockpit")
	main.sim_s = menu.transport.end_seconds - 0.01
	main._process(0.1)
	check(menu.opened and main.paused and menu.page == "transport", "passage stops at its boundary")
	menu.transport.looped = true
	menu.play_clip()
	main.sim_s = menu.transport.end_seconds - 0.01
	main._process(0.1)
	check(not menu.opened and menu.transport.playing and main.sim_s == menu.transport.start_seconds, "repeat resets voyage clock")
	for path in [menu.journal.storage_path, menu.courses.storage_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	main.queue_free()
	await process_frame
	print("Practice walkthrough: ",issues.size()," failure(s)")
	quit(0 if issues.is_empty() else 1)
