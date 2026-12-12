extends Control
## kind "matrix": a 3 x 3 matrix of figure cells (stim.cells, 9 Dictionaries with
## shape/count/fill/color; an empty Dictionary is the blank "?" cell) and a row
## of candidate cells (stim.candidates) labelled by stim.labels. Optional
## stim.prompt. Draws everything in _draw(); never reads stim.expected.

const PALETTE := [Color(0.38, 0.62, 0.98), Color(0.98, 0.62, 0.28), Color(0.36, 0.82, 0.46)]
const CELL_BG := Color(0.18, 0.21, 0.28)
const CELL_LINE := Color(0.42, 0.46, 0.56)
const CAND_BG := Color(0.22, 0.25, 0.33)
const TEXT := Color(0.92, 0.93, 0.96)

var cells: Array = []
var candidates: Array = []
var labels: Array = []
var prompt_text := ""


func set_stimulus(stim: Dictionary) -> void:
	cells = stim.get("cells", [])
	candidates = stim.get("candidates", [])
	labels = stim.get("labels", [])
	prompt_text = str(stim.get("prompt", ""))
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var w := size.x
	var h := size.y
	var top := 0.0
	if prompt_text != "":
		draw_string(font, Vector2(0, 30), prompt_text, HORIZONTAL_ALIGNMENT_CENTER, w, 24, TEXT)
		top = 44.0
	var avail_h := h - top
	# Matrix: upper ~64 % of the remaining height, square cells.
	var cell := minf(w / 3.0, avail_h * 0.64 / 3.0)
	var mx := (w - 3.0 * cell) / 2.0
	var my := top
	for i in mini(cells.size(), 9):
		var r := Rect2(mx + (i % 3) * cell + 4, my + (i / 3) * cell + 4, cell - 8, cell - 8)
		draw_rect(r, CELL_BG, true)
		draw_rect(r, CELL_LINE, false, 2.0)
		var c: Dictionary = cells[i]
		if c.is_empty():
			draw_string(font, Vector2(r.position.x, r.position.y + r.size.y / 2.0 + cell * 0.14), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(cell * 0.42), TEXT)
		else:
			_draw_figure(c, r)
	# Candidates: a row below the matrix, label under each.
	var n := candidates.size()
	if n == 0:
		return
	var cy := my + 3.0 * cell + 18.0
	var room_h := h - cy - 30.0
	var cand := minf(room_h, (w - 12.0 * (n + 1)) / float(n))
	cand = maxf(cand, 24.0)
	var row_w := n * cand + (n - 1) * 12.0
	var cx := (w - row_w) / 2.0
	for i in n:
		var r := Rect2(cx + i * (cand + 12.0), cy, cand, cand)
		draw_rect(r, CAND_BG, true)
		draw_rect(r, CELL_LINE, false, 2.0)
		_draw_figure(candidates[i], r)
		var lab := str(labels[i]) if i < labels.size() else ""
		draw_string(font, Vector2(r.position.x, r.end.y + 24.0), lab, HORIZONTAL_ALIGNMENT_CENTER, cand, 22, TEXT)


func _draw_figure(c: Dictionary, r: Rect2) -> void:
	var shape := str(c.get("shape", "circle"))
	var count := clampi(int(c.get("count", 1)), 1, 3)
	var filled := str(c.get("fill", "filled")) == "filled"
	var color: Color = PALETTE[int(c.get("color", 0)) % PALETTE.size()]
	var s := minf(r.size.x, r.size.y)
	var radius := s * 0.13
	var gap := s * 0.30
	var total := (count - 1) * gap
	var center := r.get_center()
	for k in count:
		var p := Vector2(center.x - total / 2.0 + k * gap, center.y)
		_draw_shape(shape, p, radius, filled, color)


func _draw_shape(shape: String, p: Vector2, radius: float, filled: bool, color: Color) -> void:
	var lw := maxf(2.0, radius * 0.22)
	match shape:
		"square":
			var rect := Rect2(p - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))
			draw_rect(rect, color, filled, -1.0 if filled else lw)
		"triangle":
			var pts := PackedVector2Array([
				p + Vector2(0, -radius * 1.15),
				p + Vector2(radius * 1.1, radius * 0.85),
				p + Vector2(-radius * 1.1, radius * 0.85),
			])
			if filled:
				draw_colored_polygon(pts, color)
			else:
				var closed := pts.duplicate()
				closed.append(pts[0])
				draw_polyline(closed, color, lw)
		_:
			if filled:
				draw_circle(p, radius, color)
			else:
				draw_arc(p, radius, 0.0, TAU, 40, color, lw)
