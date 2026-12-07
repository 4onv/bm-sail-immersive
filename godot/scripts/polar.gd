class_name Polar
extends RefCounted
## Boat speed from the ESTIMATED polar table (res://data/cruising-cat-46-estimate.txt).
## Bilinear interpolation. Not the manufacturer's polar.
## A missing or unusable table is NAN. It is never a guessed speed.

var twa: Array[float] = []
var tws: Array[float] = []
var grid: Array = []  # grid[i][j] = speed at twa[i], tws[j]

var _path := ""
var missing_log_count := 0
var missing_log_line := ""

func load_csv(p: String) -> bool:
	_path = p
	twa.clear()
	tws.clear()
	grid.clear()
	if not FileAccess.file_exists(p):
		_log_missing()
		return false
	var txt := FileAccess.get_file_as_string(p)
	if txt.is_empty():
		_log_missing()
		return false
	var header := false
	for raw in txt.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var cells := line.split(";")
		if line.begins_with("TWA"):
			if header:
				continue
			var speeds: Array[float] = []
			var header_ok := true
			for c in cells.slice(1):
				var parsed := _parse_cell(str(c))
				if not bool(parsed[0]):
					header_ok = false
					break
				speeds.append(float(parsed[1]))
			if not header_ok or speeds.size() < 2:
				continue
			tws = speeds
			header = true
			continue
		if not header:
			continue
		var angle := _parse_cell(str(cells[0]))
		if not bool(angle[0]):
			continue
		var row: Array[float] = []
		var row_ok := true
		for c in cells.slice(1):
			var parsed := _parse_cell(str(c))
			if not bool(parsed[0]):
				row_ok = false
				break
			row.append(float(parsed[1]))
		if not row_ok or row.size() != tws.size():
			continue
		twa.append(float(angle[1]))
		grid.append(row)
	if _rectangular():
		return true
	twa.clear()
	tws.clear()
	grid.clear()
	_log_missing()
	return false

func _parse_cell(cell: String) -> Array:
	var s := cell.strip_edges()
	if s.is_empty() or not s.is_valid_float():
		return [false, 0.0]
	var v := float(s)
	if not is_finite(v):
		return [false, 0.0]
	return [true, v]

func _rectangular() -> bool:
	if twa.size() <= 1 or tws.size() <= 1 or grid.size() != twa.size():
		return false
	var cols := tws.size()
	for row in grid:
		if typeof(row) != TYPE_ARRAY or row.size() != cols:
			return false
	return true

func _log_missing() -> void:
	if missing_log_count > 0:
		return
	var shown := _path if not _path.is_empty() else "n/a"
	missing_log_line = "bmsail: polar not loaded (%s)" % shown
	missing_log_count = 1
	print(missing_log_line)

func _idx(arr: Array[float], x: float) -> int:
	var i := 0
	while i < arr.size() - 2 and x > arr[i + 1]:
		i += 1
	return i

func speed(a: float, s: float) -> float:
	if not _rectangular():
		_log_missing()
		return NAN
	a = clampf(absf(fposmod(a + 180.0, 360.0) - 180.0), twa[0], twa[twa.size() - 1])
	s = clampf(s, tws[0], tws[tws.size() - 1])
	var i := _idx(twa, a)
	var j := _idx(tws, s)
	var ta := (a - twa[i]) / (twa[i + 1] - twa[i])
	var ts := (s - tws[j]) / (tws[j + 1] - tws[j])
	var v0 := lerpf(grid[i][j], grid[i][j + 1], ts)
	var v1 := lerpf(grid[i + 1][j], grid[i + 1][j + 1], ts)
	return lerpf(v0, v1, ta)
