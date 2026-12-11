extends RefCounted
## Inspect the real-time samples stored with a practice attempt.
var attempt: Dictionary = {}
var spec: Dictionary = {}
var rows: Array = []
var index := 0
var intervals: Array[Dictionary] = []
var interval_index := 0

func load_attempt(run: Dictionary, exercise: Dictionary) -> void:
	attempt = run
	spec = exercise
	rows = run.get("trace",[])
	index = 0
	interval_index = 0
	intervals = segments()

func band(value: Variant) -> String:
	if value == null: return "missing"
	if float(value) < float(spec.low): return "low"
	if float(value) > float(spec.high): return "high"
	return "inside"

func segments() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for i in range(rows.size()):
		var code := band(rows[i].get("v"))
		if list.is_empty() or list.back().code != code:
			list.append({"code":code,"first":i,"last":i})
		else:
			list.back().last = i
	return list

func step(amount: int) -> void:
	if not rows.is_empty(): index = posmod(index+amount,rows.size())

func next_interval() -> void:
	if intervals.is_empty(): return
	interval_index = posmod(interval_index+1,intervals.size())
	index = int(intervals[interval_index].first)

func seek_first(code: String) -> bool:
	for i in range(intervals.size()):
		if intervals[i].code == code:
			interval_index = i
			index = int(intervals[i].first)
			return true
	return false

func cursor_line() -> String:
	if rows.is_empty(): return "—"
	var width := mini(24,rows.size())
	var focus := clampi(floori(float(index)*width/rows.size()),0,width-1)
	var symbols := {"missing":"·","low":"▁","inside":"─","high":"▔"}
	var result := ""
	for i in range(width):
		if i == focus: result += "◆"
		else:
			var sample := clampi(floori(float(i)*rows.size()/width),0,rows.size()-1)
			result += str(symbols[band(rows[sample].get("v"))])
	return result

func caption(code: String, fr: bool) -> String:
	match code:
		"missing": return "Mesure absente" if fr else "Reading unavailable"
		"low": return "Sous la cible" if fr else "Below target"
		"high": return "Au-dessus de la cible" if fr else "Above target"
		_: return "Dans la cible" if fr else "Inside target"

func describe(fr: bool) -> PackedStringArray:
	var out := PackedStringArray()
	out.append(str(spec.get("fr" if fr else "en",attempt.get("id",""))))
	out.append(cursor_line())
	if rows.is_empty():
		out.append("Aucun échantillon" if fr else "No samples")
		return out
	var row: Dictionary = rows[index]
	var value: Variant = row.get("v")
	out.append("%d/%d · %.1f s · %s" % [index+1,rows.size(),float(row.s),
		"n/a" if value == null else "%.1f°" % float(value)])
	out.append(caption(band(value),fr))
	out.append(("Maintien en cours : %.1f s" if fr else "Hold at this point: %.1f s") % float(row.get("hold",0)))
	var total := float(attempt.get("elapsed",0))
	var valid := float(attempt.get("valid",0))
	if total > 0:
		out.append(("Couverture des mesures : %.0f %%" if fr else "Reading coverage: %.0f %%") % (100*valid/total))
	return out

func comparable(a: Dictionary,b: Dictionary) -> bool:
	if a.get("id") != b.get("id"):
		return false
	var first: Dictionary = a.get("origin",{})
	var second: Dictionary = b.get("origin",{})
	return first.get("file","") == second.get("file","") and first.get("date","") == second.get("date","")

func previous(list: Array, at: int) -> Dictionary:
	if at < 0 or at >= list.size(): return {}
	for i in range(at+1,list.size()):
		if comparable(list[at],list[i]):
			return list[i]
	return {}

func compare_stats(a: Dictionary,b: Dictionary,fr: bool) -> PackedStringArray:
	var out := PackedStringArray()
	if b.is_empty():
		out.append("Aucun essai antérieur pour cet exercice et ce départ" if fr else "No earlier attempt for this exercise and departure")
		return out
	out.append("Essai précédent → sélection" if fr else "Previous → selected")
	for item in [
		["elapsed","Elapsed","Durée"],
		["in_band","Inside target","Dans la cible"],
		["best_hold","Longest hold","Maintien maximal"],
	]:
		var k := str(item[0])
		out.append("%s  %.1f → %.1f s" % [item[2 if fr else 1],float(b.get(k,0)),float(a.get(k,0))])
	return out
