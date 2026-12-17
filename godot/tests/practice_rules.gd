extends SceneTree
## Exercise the rule boundaries and actual shipped bakes without requiring a controller.
const Session := preload("res://scripts/practice/session.gd")
const Catalog := preload("res://scripts/practice/exercises.gd")
const Courses := preload("res://scripts/practice/courses.gd")
const Browser := preload("res://scripts/practice/bake_browser.gd")
const Finder := preload("res://scripts/practice/clip_finder.gd")
const Instruments := preload("res://scripts/practice/instruments.gd")
const Debrief := preload("res://scripts/practice/debrief.gd")
const Transport := preload("res://scripts/practice/transport.gd")
const Coach := preload("res://scripts/practice/coach.gd")
var failures := 0
var checks := 0

func verify(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",message)
		failures += 1

func _initialize() -> void:
	for table in [Catalog.EXERCISES, Courses.TRACKS, Finder.PRESETS, Coach.GUIDE.values(), UiStrings.TABLE.values()]:
		for record in table:
			for key in record:
				if key in ["en","fr"] or key.ends_with("_en") or key.ends_with("_fr"):
					var prefix: String = key.left(-2)
					verify(not str(record.get(prefix+"en","")).is_empty() and not str(record.get(prefix+"fr","")).is_empty(), "paired translation "+key)
	catalogue()
	session_rules()
	instrument_rules()
	clip_rules()
	playback()
	debrief_rules()
	progress_rules()
	print("Practice rules: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

func catalogue() -> void:
	var ids := {}
	for spec in Catalog.EXERCISES:
		verify(not ids.has(spec.id), "unique exercise")
		ids[spec.id] = true
		verify(spec.low <= spec.high and spec.hold <= spec.timeout, "reachable time band")
		for language in ["en","fr"]:
			verify(str(spec[language]).length()>0, "exercise title")
			verify(str(spec["hint_"+language]).length()>0, "exercise hint")
			verify(Coach.field(spec.metric,"label",language)!="", "metric label")
			verify(Coach.reaction(spec,NAN,language)!="", "missing input guidance")
			verify(Coach.reaction(spec,spec.low-1,language)!="", "below-band guidance")
			verify(Coach.reaction(spec,spec.high+1,language)!="", "above-band guidance")
	for track in Courses.TRACKS:
		for id in track.stages:
			verify(ids.has(id),"course references a playable exercise")

func session_rules() -> void:
	var run := Session.new()
	var spec := {"id":"port","metric":"heading_change","low":-20,"high":-10,"hold":3,"timeout":10}
	run.begin(spec,{"heading":4.0})
	verify(run.tick(1.0,{"heading":350.0})=="","wrap north to port")
	verify(run.streak==1.0,"first second counts")
	run.tick(1.0,{"heading":NAN})
	verify(run.streak==0.0 and run.valid==1.0,"missing breaks hold")
	run.tick(1.0,{"heading":351.0})
	run.tick(1.0,{"heading":352.0})
	verify(run.tick(1.0,{"heading":353.0})=="complete","three uninterrupted seconds")
	var result := run.result()
	verify(result.elapsed==5.0 and result.in_band==4.0,"invalid value excluded")
	verify(result.best_hold==3.0 and result.valid==4.0,"real-time scoring")
	verify(run.tick(1.0,{"heading":353.0})=="","completion only once")
	run.begin(spec,{})
	verify(run.tick(0.0,{})=="" and run.elapsed==0,"paused input")
	verify(run.tick(11.0,{})=="unavailable","no measurements before timeout")
	verify(run.elapsed==10.0,"timeout capped")
	run.begin(Catalog.EXERCISES[5],{"heading":0})
	verify(is_nan(run.value_for({"target":20,"sheet":NAN})),"automatic trim is unscored")
	verify(run.value_for({"target":20,"sheet":17})==3,"manual trim error")

func instrument_rules() -> void:
	var instruments := Instruments.new()
	for i in range(130):
		instruments.sample(1,{"speed":i,"twa":-60,"heading":2,"course":358},float(i*120),float(i)/10)
	verify(instruments.rows.size()==120,"instrument capacity")
	instruments.capture()
	verify(instruments.stats().total==30,"30-second window")
	verify(instruments.stats().high==129.0,"last high")
	verify(instruments.stats().low==100.0,"window low")
	instruments.seek_extreme(false)
	verify(instruments.current().speed==100.0,"jump to low sample")
	instruments.set_reference()
	instruments.seek_extreme(true)
	verify(instruments.reference.speed==100.0,"pin survives cursor movement")
	verify(" ".join(instruments.describe(false)).contains("29.0"),"delta from pin")
	instruments.channel=9
	verify(instruments.current().offset==4.0,"course difference wraps around north")
	instruments.channel=2
	verify(instruments.stats().count==0,"absent gust has zero coverage")
	verify(instruments.sparkline()=="n/a","missing trend stays missing")
	instruments.reset()
	verify(instruments.rows.is_empty() and instruments.reference.is_empty(),"date reset clears history")

func clip_rules() -> void:
	var finder := Finder.new()
	var data := {"samples":[{"nm":0,"hours":[
		{"h":0,"wind_speed_10m":10},{"h":1,"wind_speed_10m":11},
		{"h":2,"wind_speed_10m":null},{"h":3,"wind_speed_10m":12},
		{"h":4,"wind_speed_10m":10},{"h":5,"wind_speed_10m":15}]}]}
	finder.reset(data)
	verify(finder.clips.size()==1 and finder.current().start==3,"missing value breaks clip")
	verify(finder.current().length==3,"inclusive lower limit")
	finder.duration=0
	finder.scan()
	verify(finder.clips.size()==2,"two distinct clips")
	finder.next(1)
	verify(finder.current().max==15,"peak belongs to selected clip")
	var seen_modes := {}
	for path in WeatherStore.list_baked():
		var store := WeatherStore.new()
		verify(store.load_file(path),"shipped weather loads")
		seen_modes[store.mode()]=true
		var browse := Browser.new()
		browse.reset(store.data,29.0,4*3600)
		verify(browse.distance()==30.0 and browse.hour==4,"nearest sample and starting hour")
		var original: String=JSON.stringify(store.data)
		browse.next_station(1)
		browse.next_hour(-1)
		for i in range(Browser.FIELDS.size()):
			browse.seek_peak()
			browse.next_missing()
			verify(browse.measurement(true)!="","French reading")
			browse.next_metric()
		finder.reset(store.data)
		for i in range(Finder.PRESETS.size()):
			for clip in finder.clips:
				verify(clip.length>=1 and clip.start>=0,"valid clip bounds")
			finder.cycle_preset(1)
		verify(JSON.stringify(store.data)==original,"bake never edited")
	verify(seen_modes.size()>=4,"four shipped modes")

func playback() -> void:
	var t := Transport.new()
	verify(not t.set_clip("", "label",0,0,1,48),"missing bake")
	verify(not t.set_clip("file","label",0,48,1,48),"outside window")
	verify(t.set_clip("file","label",30,2,3,48),"three-frame clip")
	verify(t.start_seconds==7200 and t.end_seconds==16200,"nearest-hour end boundary")
	verify(t.fraction(t.cursor) == 0.0, "new clip starts at zero progress")
	t.remember(14000,31)
	verify(t.cursor == t.start_seconds, "ignore unrelated voyage before play")
	verify(not t.begin("other"),"wrong departure")
	verify(t.begin("file"),"transport armed")
	verify(t.evaluate("file",8000,30,60)=="","clip in progress")
	verify(t.evaluate("file",16200,30,60)=="finish" and t.completed==1,"stop at end")
	verify(t.fraction(t.cursor) == 1.0, "completed clip stays at its last frame")
	t.looped=true
	t.begin("file")
	verify(t.evaluate("file",8000,60,60)=="loop","route end triggers loop")
	verify(t.evaluate("other",8000,20,60)=="departure","departure change stops playback")
	t.clear()
	verify(not t.configured and not t.playing,"clear transport")

func debrief_rules() -> void:
	var d := Debrief.new()
	var run := {"id":"port","origin":{"file":"one","date":"2026-12-03"},
		"elapsed":6,"valid":5,"trace":[
			{"s":1,"v":null},{"s":2,"v":-22},{"s":3,"v":-18},
			{"s":4,"v":-15},{"s":5,"v":-12},{"s":6,"v":-8}]}
	d.load_attempt(run,{"id":"port","low":-20,"high":-10,"en":"Port","fr":"Bâbord"})
	verify(d.intervals.size()==4,"group adjacent target samples")
	verify(d.seek_first("inside") and d.index==2,"first in band")
	d.next_interval()
	verify(d.index==5,"next transition")
	verify(" ".join(d.describe(true)).contains("Bâbord"),"localized debrief")
	var previous: Dictionary=run.duplicate(true)
	var other: Dictionary=run.duplicate(true)
	other.origin.file="two"
	verify(d.previous([run,other,previous],0)==previous,"compare only the same exercise and bake")
	verify(d.previous([run,other],0).is_empty(),"different departure excluded")

func progress_rules() -> void:
	var journal := preload("res://scripts/practice/journal.gd").new()
	var exercises := [{"id":"port"}, {"id":"centre"}, {"id":"trim"}]
	verify(journal.suggested_exercise(exercises) == 0, "start in curriculum order")
	journal.runs = [
		{"id":"centre", "outcome":"changed", "best_hold":9},
		{"id":"centre", "outcome":"unavailable"},
		{"id":"trim", "outcome":"expired", "valid":8, "in_band":3, "best_hold":2},
		{"id":"port", "outcome":"complete", "valid":10, "in_band":8, "best_hold":6},
	]
	verify(journal.suggested_exercise(exercises) == 2, "prioritize a still uncompleted drill")
	verify(journal.exercise_record("centre").attempts == 0, "missing and interrupted runs excluded")
	journal.runs.push_front({"id":"trim", "outcome":"complete", "valid":10, "in_band":9, "best_hold":7})
	var trim := journal.exercise_record("trim")
	verify(trim.attempts == 2 and trim.completed == 1, "count attempts and completions")
	verify(trim.last == "complete", "newest scored attempt")
	verify(trim.valid == 18 and trim.in_band == 12, "aggregate measured time")
	verify(trim.best == 7, "best uninterrupted hold")
	verify(journal.suggested_exercise(exercises) == 1, "suggest untouched drill")
