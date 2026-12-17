extends RefCounted
## A bounded cockpit log. Recorded checkpoints refer to a baked file, route position and time.
var storage_path := "user://cockpit_practice.cfg"
const LIMIT := 30
var runs: Array = []
var marks: Array = []
var error := ""

func load_local() -> void:
	var cfg := ConfigFile.new()
	var result := cfg.load(storage_path)
	if result == ERR_FILE_NOT_FOUND:
		return
	if result != OK:
		error = "read"
		return
	runs = _entries(cfg.get_value("practice", "runs", []), "outcome")
	marks = _entries(cfg.get_value("practice", "marks", []), "file")

func _entries(value: Variant, key: String) -> Array:
	var entries: Array = []
	if value is Array:
		for item in value:
			if item is Dictionary and item.has(key):
				entries.append(item)
				if entries.size() >= LIMIT:
					break
	return entries

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("practice", "runs", runs)
	cfg.set_value("practice", "marks", marks)
	error = "" if cfg.save(storage_path) == OK else "write"

func add_run(run: Dictionary) -> void:
	runs.push_front(run.duplicate(true))
	if runs.size() > LIMIT:
		runs.pop_back()
	save()

func add_mark(mark: Dictionary) -> void:
	var existing := -1
	for i in range(marks.size()):
		if str(marks[i].file) == str(mark.file) and absf(float(marks[i].seconds) - float(mark.seconds)) < 1.0 and absf(float(marks[i].nm) - float(mark.nm)) < 0.01:
			existing = i
			break
	if existing >= 0:
		marks.remove_at(existing)
	marks.push_front(mark.duplicate(true))
	if marks.size() > LIMIT:
		marks.pop_back()
	save()

func remove_mark(index: int) -> void:
	if index >= 0 and index < marks.size():
		marks.remove_at(index)
		save()

func best_for(id: String) -> Dictionary:
	var best: Dictionary = {}
	for run in runs:
		if run.get("id") != id:
			continue
		if best.is_empty() or float(run.get("best_hold", 0)) > float(best.get("best_hold", 0)):
			best = run
	return best

func totals() -> Dictionary:
	var complete := 0
	var seconds := 0.0
	var stages := {}
	for run in runs:
		seconds += float(run.get("elapsed", 0))
		if run.get("outcome") == "complete":
			complete += 1
			stages[str(run.id)] = true
	return {"runs": runs.size(), "complete": complete, "unique": stages.size(), "seconds": seconds}

## Use scored attempts in the retained log. Interruptions do not count as failed drills.
func exercise_record(id: String) -> Dictionary:
	var record := {"completed": 0, "attempts": 0, "best": 0.0, "last": "", "valid": 0.0, "in_band": 0.0}
	for attempt in runs:
		if str(attempt.get("id", "")) != id:
			continue
		var outcome := str(attempt.get("outcome", ""))
		if outcome != "complete" and outcome != "expired":
			continue
		if record.last == "":
			record.last = outcome
		record.attempts += 1
		if outcome == "complete":
			record.completed += 1
		record.best = maxf(record.best, float(attempt.get("best_hold", 0)))
		record.valid += float(attempt.get("valid", 0))
		record.in_band += float(attempt.get("in_band", 0))
	return record

## Revisit an uncompleted exercise first, then try one without a scored attempt.
## Among ties, keep curriculum order so the next choice is stable.
func suggested_exercise(exercises: Array) -> int:
	var choice := -1
	var lowest_priority := 4
	for i in range(exercises.size()):
		var record := exercise_record(str(exercises[i].id))
		var priority := 3
		if record.attempts > 0 and record.completed == 0:
			priority = 0
		elif record.attempts == 0:
			priority = 1
		elif record.last == "expired":
			priority = 2
		if priority < lowest_priority:
			choice = i
			lowest_priority = priority
	return choice
