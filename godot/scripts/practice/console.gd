extends RefCounted
## Practice is a level of the cockpit menu. XrMenu owns drawing, focus and input.
const Exercises := preload("res://scripts/practice/exercises.gd")
const Session := preload("res://scripts/practice/session.gd")
const Journal := preload("res://scripts/practice/journal.gd")
const Browser := preload("res://scripts/practice/bake_browser.gd")
var run := Session.new()
var instruments := preload("res://scripts/practice/instruments.gd").new()
var courses := preload("res://scripts/practice/courses.gd").new()
var finder := preload("res://scripts/practice/clip_finder.gd").new()
var debrief := preload("res://scripts/practice/debrief.gd").new()
var transport := preload("res://scripts/practice/transport.gd").new()
const Coach := preload("res://scripts/practice/coach.gd")
const Checkpoint := preload("res://scripts/practice/checkpoint.gd")
var latest_frame: Dictionary = {}
var journal := Journal.new()
var browse := Browser.new()
var host
var opened := false
var page := "home"
var section := 0
var drawn_lines := PackedStringArray()
var lesson := 0
var entry := 0
var mark_index := 0
var notice := ""
var was_paused := false
var entries: Array = []
func setup(parent) -> void:
	host = parent
	journal.load_local()
	courses.load_local()

func tr2(en: String, fr: String) -> String:
	return fr if host.lang == "fr" else en

func context_now() -> Dictionary:
	return {"file": host.store.path, "date": host.selected_date, "seconds": host.sim_s,
		"nm": host.progress_nm, "heading": host._heading, "mode":host.store.mode()}

func open() -> void:
	if not host.menu.is_open:
		host._open_menu()
	if transport.playing:
		transport.set_live_speed(host.time_scale)
	was_paused = host.paused
	opened = true
	notice = ""
	show_page("home")

func close() -> void:
	if opened:
		host._close_menu()

func show_page(next: String) -> void:
	page = next
	section = 0
	host.menu.highlight = 0
	render()

func back() -> void:
	match page:
		"home":
			opened = false
			host.menu.set_level(XrMenu.LEVEL_MAIN, host._menu_ctx())
		"exercise": show_page("exercises")
		"run","progress": show_page("history")
		"sample": show_page("instruments")
		"trace","run_compare","coaching": show_page("run")
		"clip_detail": show_page("clips")
		"point_compare": show_page("mark")
		"reset_course": show_page("courses")
		"mark": show_page("marks")
		_: show_page("home")

func option(action: String, en: String, fr: String) -> void:
	entries.append([action, tr2(en,fr)])

func marker_text(item: Dictionary) -> String:
	return "%s · %.1f nm · %02d:%02d" % [item.get("date",""), float(item.get("nm",0)), int(float(item.get("seconds",0))/3600), int(float(item.get("seconds",0))/60)%60]

func time_text(sec: float) -> String:
	return "%.1f s" % sec

func render() -> void:
	entries.clear()
	var lines := PackedStringArray()
	var lang_key := str(host.lang)
	var fr := lang_key == "fr"
	var spec: Dictionary = Exercises.EXERCISES[lesson]
	match page:
		"home":
			if not run.active:
				var quick := 0
				var key := "practice_start"
				if not journal.runs.is_empty():
					for i in Exercises.EXERCISES.size():
						if Exercises.EXERCISES[i].id == journal.runs[0].id:
							quick = i
							key = "practice_repeat"
							break
				entries.append(["quick:" + str(quick), UiStrings.s(key, lang_key) + " · " + str(Exercises.EXERCISES[quick][lang_key])])
			option("exercises","Helm and sheet exercises","Exercices de barre et d’écoute")
			option("weather","Browse weather frames","Parcourir la météo")
			option("marks","Saved starting points","Points de départ enregistrés")
			option("history","Practice log","Journal des exercices")
			option("courses","Training courses","Parcours guidés")
			option("instruments","Instrument history","Historique des instruments")
			option("clips","Find a weather clip","Rechercher un passage météo")
			if transport.configured: option("transport","Clip playback","Lecture du passage")
			if run.active:
				option("stop","End this attempt","Terminer cet essai")
			option("close","Return to sailing","Retour au simulateur")
			if was_paused:
				option("resume","Resume voyage clock","Reprendre le temps simulé")
		"exercises":
			lines.append(tr2("SELECT AN EXERCISE","CHOISIR UN EXERCICE"))
			lines.append("%d / %d" % [lesson+1, Exercises.EXERCISES.size()])
			lines.append(str(spec[lang_key]))
			lines.append(str(spec["hint_"+lang_key]))
			option("exercise","Inspect target","Voir la cible")
			option("lesson+","Next exercise","Exercice suivant")
			option("lesson-","Previous exercise","Exercice précédent")
		"exercise":
			lines.append(str(spec[lang_key]))
			lines.append(Coach.field(str(spec.metric),"label",lang_key))
			lines.append(Coach.field(str(spec.metric),"observe",lang_key))
			lines.append(str(spec["hint_"+lang_key]))
			lines.append(tr2("Target","Cible")+"  %.0f…%.0f° · %.0f s" % [spec.low,spec.high,spec.hold])
			lines.append(tr2("Time limit","Temps limite")+"  "+time_text(spec.timeout))
			var best := journal.best_for(str(spec.id))
			if not best.is_empty():
				lines.append(tr2("Best hold","Meilleur maintien")+"  "+time_text(float(best.best_hold)))
			option("begin","Start at current position","Commencer ici")
			option("exercises","Choose another","Autre exercice")
		"courses":
			var course := courses.active_course()
			lines.append(str(course[lang_key]))
			lines.append(str(course["goal_"+lang_key]))
			lines.append(tr2("Stages completed","Étapes réussies")+"  %d / %d" % [courses.stage(),course.stages.size()])
			lines.append(tr2("Course completions","Parcours terminés")+"  "+str(courses.graduated.get(course.id,0)))
			if courses.next_exercise() != "":
				for item in Exercises.EXERCISES:
					if item.id == courses.next_exercise():
						option("course_start", "Start: "+str(item.en),"Commencer : "+str(item.fr))
						break
			option("course+","Next course","Parcours suivant")
			option("course-","Previous course","Parcours précédent")
			if courses.stage() > 0:
				option("reset_course","Restart course","Recommencer le parcours")
		"reset_course":
			lines.append(tr2("Reset progress in this course?","Réinitialiser ce parcours ?"))
			option("course_reset_yes","Restart stages","Recommencer les étapes")
			option("courses","Keep progress","Garder la progression")
		"instruments":
			lines.append_array(instruments.describe(fr))
			option("instrument+","Next instrument","Instrument suivant")
			option("span","Change time window","Changer la durée")
			option("sample","Inspect samples","Examiner les mesures")
		"sample":
			lines.append_array(instruments.describe(fr))
			option("sample-","Earlier sample","Mesure précédente")
			option("sample+","Later sample","Mesure suivante")
			option("min","Lowest reading","Valeur minimale")
			option("max","Highest reading","Valeur maximale")
			option("pin","Pin comparison reading","Mémoriser la mesure")
		"weather":
			lines.append(host.store.label(lang_key))
			lines.append("%.1f nm · %s" % [browse.distance(),browse.time_label(fr)])
			lines.append(browse.measurement(fr)+"   "+browse.spread(fr))
			option("hour+","Next hour","Heure suivante")
			option("hour-","Previous hour","Heure précédente")
			option("station","Next route sample","Point suivant")
			option("metric","Change measurement","Changer de mesure")
			option("peak","Find maximum","Trouver le maximum")
			option("missing","Find missing reading","Trouver une valeur absente")
			option("jump","Start simulation here","Démarrer ici")
		"clips":
			lines.append_array(finder.describe(fr))
			option("clip_preset","Change conditions","Changer les conditions")
			option("clip_length","Change duration","Changer la durée")
			option("clip_station","Change route sample","Changer de point")
			if not finder.clips.is_empty():
				option("clip_detail","Use this clip","Utiliser ce passage")
				option("clip_next","Next match","Passage suivant")
		"clip_detail":
			lines.append_array(finder.describe(fr))
			option("clip_jump","Load starting frame","Charger la première heure")
			option("clip_end","Inspect ending frame","Examiner la dernière heure")
			option("clip_mark","Save starting point","Enregistrer le départ")
			option("configure","Rehearse this clip","Répéter ce passage")
		"transport":
			lines.append_array(transport.summary(fr))
			if transport.can_resume(host.store.path):
				option("resume_clip","Resume from stop","Reprendre au dernier arrêt")
			option("play_clip","Play from start","Lire depuis le début")
			option("loop_clip","Loop: "+str(transport.looped),"Boucle : "+("oui" if transport.looped else "non"))
			option("clip_speed","Speed ×"+str(transport.SPEEDS[transport.speed_index]),"Vitesse ×"+str(transport.SPEEDS[transport.speed_index]))
			if transport.playing: option("stop_clip","End rehearsal","Terminer la répétition")
			option("discard_clip","Clear clip selection","Effacer la sélection")
		"marks":
			lines.append(tr2("SAVED STARTING POINTS","POINTS DE DÉPART"))
			option("save","Save current time and position","Enregistrer ce point")
			if not journal.marks.is_empty():
				mark_index = clampi(mark_index,0,journal.marks.size()-1)
				lines.append(marker_text(journal.marks[mark_index]))
				option("mark","Inspect selected point","Examiner ce point")
				option("mark+","Next saved point","Point enregistré suivant")
		"mark":
			lines.append(marker_text(journal.marks[mark_index]))
			lines.append(str(journal.marks[mark_index].file).get_file())
			option("recall","Resume from this point","Reprendre ici")
			option("point_compare","Compare instruments","Comparer les instruments")
			option("delete","Remove this saved point","Effacer ce point")
			option("marks","All saved points","Tous les points")
		"point_compare":
			lines.append_array(Checkpoint.compare(journal.marks[mark_index],latest_frame,fr))
			option("mark","Back to saved point","Retour au point")
		"progress":
			var record := journal.exercise_record(str(spec.id))
			lines.append(tr2("EXERCISE PROGRESS", "SUIVI DES EXERCICES"))
			lines.append(str(spec[lang_key]))
			lines.append(tr2("Completed / scored", "Réussis / évalués") + "  %d / %d" % [record.completed, record.attempts])
			if record.valid > 0:
				lines.append(tr2("Time in target", "Temps dans la cible") + "  %.0f %%" % (100.0 * record.in_band / record.valid))
				lines.append(tr2("Best hold", "Meilleur maintien") + "  " + time_text(record.best))
			else:
				lines.append(tr2("No scored readings yet", "Aucune mesure évaluée"))
			option("exercise", "Practice this exercise", "Faire cet exercice")
			option("progress_next", "Next exercise", "Exercice suivant")
			option("progress_prev", "Previous exercise", "Exercice précédent")
			option("suggest", "Find next exercise to practice", "Trouver un exercice à travailler")
		"history":
			option("progress", "Review exercise progress", "Consulter le suivi des exercices")
			var totals := journal.totals()
			lines.append(tr2("PRACTICE LOG","JOURNAL"))
			lines.append("%d / %d · %.0f s" % [totals.complete,totals.runs,totals.seconds])
			if not journal.runs.is_empty():
				entry = clampi(entry,0,journal.runs.size()-1)
				var result: Dictionary = journal.runs[entry]
				lines.append(result_title(result))
				lines.append(marker_text(result.origin))
				option("run","Read debrief","Lire le bilan")
				option("entry+","Next attempt","Essai suivant")
			else:
				lines.append(tr2("Complete an exercise to record a result.","Terminez un exercice pour enregistrer un résultat."))
				option("exercises","Choose exercise","Choisir un exercice")
		"run":
			var result: Dictionary = journal.runs[entry]
			lines.append(result_title(result))
			lines.append(marker_text(result.origin))
			lines.append(tr2("Elapsed","Durée")+"  "+time_text(result.elapsed))
			lines.append(tr2("Inside target","Dans la cible")+"  "+time_text(result.in_band))
			lines.append(tr2("Longest hold","Meilleur maintien")+"  "+time_text(result.best_hold))
			lines.append(tr2("Measured range","Plage mesurée")+"  "+reading(result.min)+" … "+reading(result.max))
			option("retry","Retry exercise here","Réessayer ici")
			option("trace","Inspect attempt timeline","Examiner la chronologie")
			option("coaching","Review control technique","Revoir la technique")
			option("run_compare","Compare with previous attempt","Comparer à l’essai précédent")
			option("courses","Training courses","Parcours guidés")
			option("history","All attempts","Tous les essais")
		"trace":
			lines.append_array(debrief.describe(fr))
			option("trace_next","Later sample","Mesure suivante")
			option("trace_prev","Earlier sample","Mesure précédente")
			option("trace_interval","Next change of state","Changement d’état suivant")
			option("trace_first","First sample in target","Première mesure dans la cible")
		"run_compare":
			lines.append_array(debrief.compare_stats(journal.runs[entry],debrief.previous(journal.runs,entry),fr))
			option("run","Back to attempt","Retour à l’essai")
		"coaching":
			var result: Dictionary = journal.runs[entry]
			for item in Exercises.EXERCISES:
				if item.id == result.id:
					lines.append_array(Coach.report(item,result,lang_key))
					break
			option("retry","Try again","Réessayer")
			option("trace","Inspect attempt timeline","Examiner la chronologie")
	if notice != "":
		lines.insert(0, notice)
	if journal.error != "":
		lines.insert(0, tr2("Device log storage unavailable","Stockage du journal indisponible"))
	draw_sections(lines)

## Keep every action reachable with the same trigger, D-pad and ray as Free Sail.
## Measure actual word wrapping before reserving room for Next and Back.
func draw_sections(lines: PackedStringArray) -> void:
	var sheets: Array = [[]]
	var used := 0
	var header := UiStrings.s("menu_practice", host.lang)
	var all_items: Array = []
	for line in lines:
		if not line.is_empty():
			all_items.append(["", line])
	all_items.append_array(entries)
	for item in all_items:
		var count := XrMenu.rendered_lines(str(item[1]))
		if used + count > XrMenu.MAX_LINES - 3 and used > 0:
			sheets.append([])
			used = 0
		sheets.back().append(item)
		used += count
	section = clampi(section, 0, sheets.size() - 1)
	var rows: Array[Dictionary] = []
	for item in sheets[section]:
		rows.append({"id":item[0], "text":item[1], "enabled":item[0] != ""})
	if sheets.size() > 1:
		header += "  %d / %d" % [section + 1, sheets.size()]
		rows.append({"id":"more:" + str(sheets.size()), "text":UiStrings.s("practice_more", host.lang), "enabled":true})
	rows.append({"id":"back", "text":UiStrings.s("menu_back", host.lang), "enabled":true})
	var selected: int = host.menu.highlight
	if selected >= rows.size() or not rows[selected].enabled:
		selected = 0
		while not rows[selected].enabled:
			selected += 1
	drawn_lines = PackedStringArray([header])
	for row in rows:
		drawn_lines.append(row.text)
	host.menu.draw_practice(header, rows, selected)

func result_title(result: Dictionary) -> String:
	var title := str(result.id)
	for item in Exercises.EXERCISES:
		if item.id == result.id:
			title = str(item[host.lang])
			break
	var outcomes := {"complete":tr2("Completed","Réussi"),"expired":tr2("Time limit","Temps écoulé"),
		"unavailable":tr2("No readings","Données absentes"),"ended":tr2("Ended","Terminé"),"changed":tr2("Changed scene","Changement")}
	return title+" · "+str(outcomes.get(result.outcome,result.outcome))

func reading(value: Variant) -> String:
	return "%.1f°" % float(value) if value != null and is_finite(float(value)) else "n/a"

func record_end(reason: String) -> void:
	if run.active:
		run.finish(reason)
		journal.add_run(run.result())
		entry = 0

func begin() -> void:
	if host.no_data:
		notice = tr2("Choose a baked departure first.","Choisissez une date avec données.")
		render()
		return
	record_end("ended")
	run.begin(Exercises.EXERCISES[lesson],context_now())
	close()
	host.paused = false

func select_row(action: String) -> void:
	if action == "":
		return
	if action == "back":
		back()
		return
	if action.begins_with("more:"):
		section = (section + 1) % int(action.get_slice(":", 1))
		host.menu.highlight = 0
		render()
		return
	if action.begins_with("quick:"):
		lesson = int(action.get_slice(":", 1))
		courses.leave()
		begin()
		return
	notice = ""
	match action:
		"close": close()
		"resume": close(); host.paused = false
		"exercises","exercise","history","run","marks","mark": show_page(action)
		"progress":
			show_page("progress")
		"progress_next","progress_prev":
			lesson = posmod(lesson + (1 if action == "progress_next" else -1), Exercises.EXERCISES.size())
		"suggest":
			lesson = journal.suggested_exercise(Exercises.EXERCISES)
			var record := journal.exercise_record(str(Exercises.EXERCISES[lesson].id))
			if record.attempts == 0:
				notice = tr2("Try this for the first time", "À découvrir")
			elif record.last == "expired":
				notice = tr2("Try again after a timed-out attempt", "Réessayez après un essai hors délai")
			else:
				notice = tr2("Revisit a completed exercise", "Refaites un exercice réussi")
		"weather":
			if host.no_data:
				notice = tr2("No weather at this departure","Météo indisponible à cette date")
			else:
				browse.reset(host.store.data,host.progress_nm,host.sim_s)
				show_page("weather")
		"clips":
			finder.reset(host.store.data)
			show_page("clips")
		"clip_preset": finder.cycle_preset(1); show_page("clips")
		"clip_length": finder.cycle_duration(); show_page("clips")
		"clip_station": finder.cycle_station(); show_page("clips")
		"clip_next": finder.next(1)
		"clip_detail","run_compare","transport","point_compare","coaching": show_page(action)
		"configure":
			var clip := finder.current()
			if not clip.is_empty():
				var count: int = finder.data.samples[int(clip.station)].hours.size()
				transport.set_clip(host.store.path,host.store.label(host.lang),clip.nm,clip.start,clip.length,count)
				transport.set_live_speed(host.time_scale)
				show_page("transport")
		"play_clip": play_clip()
		"loop_clip": transport.looped = not transport.looped
		"resume_clip": play_clip(true)
		"clip_speed":
			var speed := transport.next_speed(1)
			if transport.playing:
				host.time_scale = speed
		"stop_clip":
			transport.remember(host.sim_s, host.progress_nm)
			transport.stop("user")
			show_page("transport")
		"discard_clip": transport.clear(); show_page("home")
		"clip_jump","clip_end","clip_mark":
			var clip := finder.current()
			if not clip.is_empty():
				var point := context_now()
				point.nm = clip.nm
				point.seconds = float(clip.start + (clip.length-1 if action=="clip_end" else 0))*3600
				if action=="clip_mark":
					journal.add_mark(point)
					mark_index = 0
					show_page("marks")
				else:
					recall(point)
		"trace":
			var result: Dictionary = journal.runs[entry]
			for item in Exercises.EXERCISES:
				if item.id == result.id:
					debrief.load_attempt(result,item)
					show_page("trace")
					break
		"trace_next": debrief.step(1)
		"trace_prev": debrief.step(-1)
		"trace_interval": debrief.next_interval()
		"trace_first":
			if not debrief.seek_first("inside"):
				notice = tr2("No sample reached target","Aucune mesure dans la cible")
		"lesson+": lesson = posmod(lesson+1,Exercises.EXERCISES.size())
		"lesson-": lesson = posmod(lesson-1,Exercises.EXERCISES.size())
		"begin": courses.leave(); begin()
		"courses","sample","reset_course": show_page(action)
		"course+": courses.next(1); show_page("courses")
		"course-": courses.next(-1); show_page("courses")
		"course_reset_yes": courses.restart(); show_page("courses")
		"course_start":
			var target := courses.enroll()
			for i in range(Exercises.EXERCISES.size()):
				if Exercises.EXERCISES[i].id == target:
					lesson = i
					begin()
					break
		"instruments": instruments.capture(); show_page("instruments")
		"instrument+": instruments.next_channel()
		"span": instruments.next_span()
		"sample-": instruments.step(-1)
		"sample+": instruments.step(1)
		"min": instruments.seek_extreme(false)
		"max": instruments.seek_extreme(true)
		"pin": instruments.set_reference()
		"stop": record_end("ended"); show_page("history")
		"hour+": browse.next_hour(1)
		"hour-": browse.next_hour(-1)
		"station": browse.next_station(1)
		"metric": browse.next_metric()
		"peak":
			if not browse.seek_peak(): notice = tr2("No available reading","Aucune valeur disponible")
		"missing":
			if not browse.next_missing(): notice = tr2("All frames have a value","Toutes les heures ont une valeur")
		"jump":
			var data := context_now()
			data.nm = browse.distance()
			data.seconds = float(browse.hour)*3600.0
			recall(data)
		"save":
			if not host.no_data:
				journal.add_mark(Checkpoint.capture(host,context_now(),latest_frame))
				mark_index = 0
				notice = tr2("Point saved","Point enregistré")
		"mark+": mark_index = posmod(mark_index+1,journal.marks.size())
		"entry+": entry = posmod(entry+1,journal.runs.size())
		"delete": journal.remove_mark(mark_index); show_page("marks")
		"recall": recall(journal.marks[mark_index])
		"retry":
			for i in range(Exercises.EXERCISES.size()):
				if Exercises.EXERCISES[i].id == journal.runs[entry].id:
					lesson = i
					show_page("exercise")
					break
	if opened:
		render()

func recall(point: Dictionary) -> void:
	var index: int = host.files.find(str(point.file))
	if index < 0:
		notice = tr2("Bake unavailable","Données indisponibles")
		return
	record_end("changed")
	host._load_index(index)
	if host.store.path != point.file or host.no_data:
		notice = tr2("Departure unavailable","Date indisponible")
		return
	host.sim_s = clampf(float(point.seconds),0,47.999*3600)
	# Start just inside the last sample so the next update does not immediately restart the leg.
	host.progress_nm = clampf(float(point.nm),0,maxf(0,float(host.leg.length_nm)-0.01))
	host.helm.reset()
	host.phys_state = BoatPhysics.start_state()
	Checkpoint.restore(host,point)
	close()
	host.paused = true

func play_clip(resume := false) -> void:
	if resume and not transport.can_resume(host.store.path):
		notice = tr2("Resume unavailable","Reprise indisponible")
		return
	var point := {"file": transport.file,
		"seconds": transport.cursor if resume else transport.start_seconds,
		"nm": transport.resume_nm if resume else transport.start_nm}
	if not host.files.has(transport.file):
		notice = tr2("Bake unavailable","Données indisponibles")
		return
	recall(point)
	if host.no_data or not transport.begin(host.store.path): return
	transport.remember(host.sim_s, host.progress_nm)
	host.time_scale = float(transport.SPEEDS[transport.speed_index])
	host.paused = false

func after_advance() -> bool:
	var action := transport.evaluate(host.store.path,host.sim_s,host.progress_nm,float(host.leg.length_nm))
	if action=="loop":
		play_clip()
		return true
	if action=="finish":
		record_end("ended")
		if not opened: open()
		host.paused = true
		was_paused = true
		show_page("transport")
		return true
	return false

func tick(dt: float, frame: Dictionary) -> void:
	latest_frame = frame
	if not opened and not host.paused:
		instruments.sample(dt,frame,host.sim_s,host.progress_nm)
	if not run.active or opened or host.paused:
		return
	var end := run.tick(dt, frame)
	if end != "":
		if end == "complete": courses.credit(str(run.exercise.id))
		journal.add_run(run.result())
		entry = 0
		open()
		show_page("run")

func strip() -> String:
	return "%s · %s · %.0f…%.0f° · %.1f / %.0f s\n%s" % [
		UiStrings.s("practice_target",host.lang), reading(run.latest),run.exercise.low,run.exercise.high,
		run.streak, run.exercise.hold, Coach.reaction(run.exercise,run.latest,host.lang)]
