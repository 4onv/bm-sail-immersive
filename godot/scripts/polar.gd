class_name Polar
extends RefCounted
## Boat speed from the ESTIMATED polar CSV (data/polar/cruising-cat-46-estimate.csv).
## Bilinear interpolation. Not the manufacturer's polar.

var twa: Array[float] = []
var tws: Array[float] = []
var grid: Array = []  # grid[i][j] = speed at twa[i], tws[j]

func load_csv(p: String) -> bool:
	var txt := FileAccess.get_file_as_string(p)
	if txt.is_empty():
		return false
	for line in txt.split("\n", false):
		if line.begins_with("#"):
			continue
		var cells := line.split(";")
		if line.begins_with("TWA"):
			for c in cells.slice(1):
				tws.append(float(c))
		else:
			twa.append(float(cells[0]))
			var row: Array[float] = []
			for c in cells.slice(1):
				row.append(float(c))
			grid.append(row)
	return twa.size() > 1 and tws.size() > 1

func _idx(arr: Array[float], x: float) -> int:
	var i := 0
	while i < arr.size() - 2 and x > arr[i + 1]:
		i += 1
	return i

func speed(a: float, s: float) -> float:
	a = clampf(absf(fposmod(a + 180.0, 360.0) - 180.0), twa[0], twa[twa.size() - 1])
	s = clampf(s, tws[0], tws[tws.size() - 1])
	var i := _idx(twa, a)
	var j := _idx(tws, s)
	var ta := (a - twa[i]) / (twa[i + 1] - twa[i])
	var ts := (s - tws[j]) / (tws[j + 1] - tws[j])
	var v0 := lerpf(grid[i][j], grid[i][j + 1], ts)
	var v1 := lerpf(grid[i + 1][j], grid[i + 1][j + 1], ts)
	return lerpf(v0, v1, ta)
