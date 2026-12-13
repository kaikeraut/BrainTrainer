extends Control
## kind "color_shape": a rule cue (stim.cue, e.g. "SHAPE?") above one shape
## (stim.shape: "circle" | "square") filled in stim.color ("red" | "blue").
## The cue is drawn alone for stim.pre_cue_ms, then the shape appears.
## Never reads stim.expected.

const COLORS := {"red": Color(0.93, 0.25, 0.25), "blue": Color(0.3, 0.5, 0.98)}
const CUE_COLOR := Color(0.92, 0.92, 0.96)

var cue := ""
var shape := "circle"
var color := Color.WHITE
var shape_visible := false
var _gen := 0


func set_stimulus(stim: Dictionary) -> void:
	cue = str(stim.get("cue", ""))
	shape = str(stim.get("shape", "circle"))
	color = Settings.color_for(str(stim.get("color", "red")), COLORS.get(str(stim.get("color", "red")), Color.WHITE))
	_gen += 1
	var g := _gen
	var lead := int(stim.get("pre_cue_ms", 0))
	shape_visible = lead <= 0
	queue_redraw()
	if lead > 0 and is_inside_tree():
		get_tree().create_timer(lead / 1000.0).timeout.connect(func():
			if g == _gen and is_instance_valid(self):
				shape_visible = true
				queue_redraw())
	elif lead > 0:
		shape_visible = true
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var cue_size := 44
	if font != null and cue != "":
		draw_string(font, Vector2(0, size.y * 0.18), cue, HORIZONTAL_ALIGNMENT_CENTER, size.x, cue_size, CUE_COLOR)
	if not shape_visible:
		return
	var r := minf(size.x, size.y) * 0.2
	var center := Vector2(size.x / 2.0, size.y * 0.6)
	if shape == "square":
		draw_rect(Rect2(center - Vector2(r, r), Vector2(2.0 * r, 2.0 * r)), color, true)
	else:
		draw_circle(center, r, color)
