extends Control
## kind "shape_pair": two polyominoes side by side on a dark panel. stim.left and
## stim.right are Arrays of [x, y] unit cells; the right figure is drawn rotated by
## stim.angle degrees around its centroid. Never reads stim.expected.

const BG := Color(0.08, 0.09, 0.12)
const DIVIDER := Color(0.28, 0.31, 0.38)
const FILL := Color(0.55, 0.78, 0.98)
const EDGE := Color(0.10, 0.14, 0.22)

var left: Array = []
var right: Array = []
var angle_deg := 0.0


func set_stimulus(stim: Dictionary) -> void:
	left = stim.get("left", [])
	right = stim.get("right", [])
	angle_deg = float(stim.get("angle", 0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG, true)
	var half := size.x / 2.0
	draw_line(Vector2(half, size.y * 0.1), Vector2(half, size.y * 0.9), DIVIDER, 2.0)
	var cell := minf(half, size.y) / 10.0
	_draw_shape(left, Vector2(half * 0.5, size.y * 0.5), 0.0, cell)
	_draw_shape(right, Vector2(half * 1.5, size.y * 0.5), deg_to_rad(angle_deg), cell)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_shape(cells: Array, center: Vector2, rot: float, cell: float) -> void:
	if cells.is_empty():
		return
	var cx := 0.0
	var cy := 0.0
	for c in cells:
		cx += float(c[0]) + 0.5
		cy += float(c[1]) + 0.5
	cx /= cells.size()
	cy /= cells.size()
	draw_set_transform(center, rot, Vector2.ONE)
	for c in cells:
		var r := Rect2((float(c[0]) - cx) * cell, (float(c[1]) - cy) * cell, cell, cell)
		draw_rect(r, FILL, true)
		draw_rect(r, EDGE, false, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
