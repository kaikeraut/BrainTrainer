class_name UIDots
extends Control
## Trial dots under the task HUD (frame 05): one per trial of the round. Teal is
## correct, red wrong, amber too slow, white the current trial, dark still to come.
## Shrinks the dots when a long round would not fit the width.

var colors: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(0, UIStyle.px(10))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_colors(c: Array) -> void:
	colors = c
	queue_redraw()


func _draw() -> void:
	var n := colors.size()
	if n == 0:
		return
	var d := float(UIStyle.px(10))
	var gap := float(UIStyle.px(5))
	var need := n * d + (n - 1) * gap
	if need > size.x and need > 0.0:
		var s := size.x / need
		d *= s
		gap *= s
		need = size.x
	var x := (size.x - need) / 2.0 + d / 2.0
	var y := size.y / 2.0
	for c in colors:
		draw_circle(Vector2(x, y), d / 2.0, c, true, -1.0, true)
		x += d + gap
