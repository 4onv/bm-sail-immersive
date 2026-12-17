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
	key.keycode = KEY_TAB
	main._unhandled_input(key)
	check(main.menu.is_open, "Tab opens the cockpit menu")
	choose(main,"practice")
	var clock_before: float = main.sim_s
	main._process(0.25)
	check(menu.opened and main.sim_s == clock_before, "practice holds clock")
	var lang_before: String = main.lang
	main._on_xr_button("grip_click","right_hand")
	check(main.lang != lang_before and menu.opened, "grip stays language")
	main._on_xr_button("grip_click","right_hand")
	choose(main,"quick:0")
	check(menu.run.active and not main.paused and not menu.opened, "start returns to live helm")
	var h := float(menu.run.baseline_heading)
	var frame := {"heading": wrapf(h-16,0,360), "course":h, "twa":80, "sheet":18, "target":18}
	for i in range(5):
		menu.tick(1.0,frame)
	check(menu.opened and menu.page == "run", "completion opens debrief")
	check(menu.journal.runs[0].outcome == "complete", "hold scored")
	menu.show_page("home")
	choose(main,"weather")
	check(menu.page == "weather", "weather accessible from home")
	menu.browse.next_station(1)
	menu.browse.next_hour(4)
	menu.browse.next_metric()
	check(menu.browse.seek_peak(), "find a peak in shipped bake")
	menu.render()
	check(" ".join(menu.drawn_lines).contains("nm"), "selected station shown")
	var point: Dictionary = menu.context_now()
	point.seconds = 6 * 3600.0
	point.nm = 30.0
	menu.recall(point)
	check(main.paused and main.sim_s == 21600.0 and main.progress_nm == 30.0, "resume selected clip paused")
	main._toggle_credits()
	main._on_xr_button("primary_click","right_hand")
	check(not menu.opened and main.hud_panel.is_open, "Credits stays separate")
	main._toggle_credits()
	main._on_xr_button("menu_button","left_hand")
	main._process(0.7)
	main._on_xr_button_released("menu_button","left_hand")
	check(main.menu.is_open, "long press opens menu")
	choose(main,"practice")
	check(menu.opened and main.menu.activate() == "quick:0", "repeat is first")
	choose(main,"quick:0")
	check(menu.run.active and menu.run.exercise.id == "port-turn", "repeat starts same drill")
	main._open_menu()
	choose(main,"practice")
	var before: float = menu.run.elapsed
	main._process(1.0)
	check(menu.run.elapsed == before, "open menu freezes scoring")
	menu.select_row("stop")
	menu.show_page("home")
	choose(main,"exercises")
	menu.select_row("lesson+")
	menu.select_row("lesson+")
	choose(main,"exercise")
	choose(main,"begin")
	for i in 300:
		main._process(1.0/30)
		if menu.opened:
			break
	check(menu.opened and menu.journal.runs[0].id == "centre" and menu.journal.runs[0].outcome == "complete", "live simulation scores centre drill")
	check(menu.transport.set_clip(main.store.path, "Test passage", 0, 1, 2, 48), "configure passage")
	menu.play_clip()
	check(not main.paused and not menu.opened and menu.transport.playing, "start passage in cockpit")
	main._process(0.5)
	var stop_s: float = main.sim_s
	var stop_nm: float = main.progress_nm
	menu.open()
	menu.show_page("transport")
	menu.select_row("clip_speed")
	check(main.time_scale == 600.0, "changing rehearsal speed updates the running clock")
	menu.select_row("stop_clip")
	check(menu.transport.can_resume(main.store.path), "user stop offers resume")
	check(not menu.transport.can_resume("missing"), "never resume on another departure")
	menu.close()
	main._process(0.25)
	check(main.sim_s > stop_s and menu.transport.cursor == stop_s, "free sailing cannot move a stopped rehearsal")
	menu.open()
	menu.show_page("transport")
	choose(main,"resume_clip")
	check(not main.paused and menu.transport.playing and is_equal_approx(main.sim_s,stop_s), "resume from saved voyage time")
	check(is_equal_approx(main.progress_nm,stop_nm), "resume from saved route position")
	main.sim_s = menu.transport.end_seconds - 0.01
	main._process(0.1)
	check(menu.opened and main.paused and menu.page == "transport", "passage stops at its boundary")
	check(not menu.transport.can_resume(main.store.path), "completed pass offers replay only")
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

func choose(scene, id: String) -> void:
	for i in scene.menu.rows.size():
		if scene.menu.rows[i].id == id:
			scene.menu.set_highlight(i)
			scene._on_xr_button("trigger_click", "right_hand")
			return
	check(false, "missing menu action " + id)
