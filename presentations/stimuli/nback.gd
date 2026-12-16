extends Control
## kind "nback": a colored square at stim.position (0..8) on a 3x3 grid, stim.color_index.

const PALETTE := [Color(0.93, 0.3, 0.3), Color(0.3, 0.8, 0.4), Color(0.3, 0.55, 0.98), Color(0.98, 0.85, 0.25), Color(0.85, 0.4, 0.9), Color(0.3, 0.85, 0.85)]
var pos := -1
var color := Color.WHITE


func set_stimulus(stim: Dictionary) -> void:
	pos = int(stim.get("position", -1))
	color = PALETTE[int(stim.get("color_index", 0)) % PALETTE.size()]
	queue_redraw()


func clear_stimulus() -> void:
	## Round 8: the 9 squares stay; only the coloured square goes.
	pos = -1
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var cell := s / 3.0
	var ox := (size.x - s) / 2.0
	var oy := (size.y - s) / 2.0
	for i in 9:
		var r := Rect2(ox + (i % 3) * cell + 6, oy + (i / 3) * cell + 6, cell - 12, cell - 12)
		draw_rect(r, Color(0.2, 0.23, 0.3), true)
	if pos >= 0 and visible:
		var r := Rect2(ox + (pos % 3) * cell + 18, oy + (pos / 3) * cell + 18, cell - 36, cell - 36)
		draw_rect(r, color, true)
