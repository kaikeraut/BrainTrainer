extends Control
## kind "arrows": a horizontal row of arrows. stim.direction is the centre
## arrow ("left"/"right"), stim.flanker_direction the flankers',
## stim.left_flankers / stim.right_flankers their counts. stim.style == "fish"
## draws simple fish instead of arrows. Optional stim.prompt.
## Round 8: stim.preview draws grey dots where the arrows will go (a longer row
## shows on its own before the next item).

const ARROW := Color(0.92, 0.94, 0.98)
const FISH := Color(0.98, 0.72, 0.25)
const FISH_EYE := Color(0.12, 0.12, 0.16)

var prompt: Label
var center_dir := 1
var flank_dir := 1
var left_n := 1
var right_n := 1
var style := "arrows"
var preview := false


func _ready() -> void:
	if prompt:
		return
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y = 10
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 28)
	add_child(prompt)


func set_stimulus(stim: Dictionary) -> void:
	if prompt == null:
		_ready()
	center_dir = -1 if str(stim.get("direction", "right")) == "left" else 1
	flank_dir = -1 if str(stim.get("flanker_direction", "right")) == "left" else 1
	left_n = maxi(0, int(stim.get("left_flankers", 1)))
	right_n = maxi(0, int(stim.get("right_flankers", 1)))
	style = str(stim.get("style", "arrows"))
	preview = bool(stim.get("preview", false))
	prompt.text = "" if preview else str(stim.get("prompt", ""))
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var n := left_n + 1 + right_n
	var cell := minf(size.x * 0.92 / float(n), minf(size.y * 0.5, 150.0))
	var row_w := cell * n
	var ox := (size.x - row_w) / 2.0 + cell / 2.0
	var cy := size.y / 2.0
	for i in n:
		var dir := center_dir if i == left_n else flank_dir
		var c := Vector2(ox + i * cell, cy)
		if preview:
			draw_circle(c, cell * 0.1, UIStyle.MUTED, true, -1.0, true)
		elif style == "fish":
			_draw_fish(c, cell, dir)
		else:
			_draw_arrow(c, cell, dir)


func _draw_arrow(c: Vector2, cell: float, dir: int) -> void:
	var L := cell * 0.78
	var t := cell * 0.09
	var head_len := cell * 0.34
	var head_h := cell * 0.26
	var tip := c + Vector2(dir * L / 2.0, 0)
	var base_x := tip.x - dir * head_len
	var shaft_from := c.x - dir * L / 2.0
	var r := Rect2(minf(shaft_from, base_x), c.y - t, absf(base_x - shaft_from), 2.0 * t)
	draw_rect(r, ARROW, true)
	var tri := PackedVector2Array([tip, Vector2(base_x, c.y - head_h), Vector2(base_x, c.y + head_h)])
	draw_colored_polygon(tri, ARROW)


func _draw_fish(c: Vector2, cell: float, dir: int) -> void:
	var rx := cell * 0.30
	var ry := cell * 0.18
	var body := PackedVector2Array()
	for k in 28:
		var a := TAU * k / 28.0
		body.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(body, FISH)
	var tail := PackedVector2Array([
		c + Vector2(-dir * rx * 0.75, 0),
		c + Vector2(-dir * rx * 1.45, -ry * 1.1),
		c + Vector2(-dir * rx * 1.45, ry * 1.1),
	])
	draw_colored_polygon(tail, FISH)
	draw_circle(c + Vector2(dir * rx * 0.55, -ry * 0.25), maxf(2.0, ry * 0.18), FISH_EYE)
