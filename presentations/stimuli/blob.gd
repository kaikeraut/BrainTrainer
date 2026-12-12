extends Control
## kind "blob": one big filled circle in stim.color (a colour id or hex string)
## at horizontal position stim.x_frac (0..1, default 0.5). Optional stim.prompt.

const COLORS := {"red": Color(0.93, 0.25, 0.25), "green": Color(0.25, 0.8, 0.35), "blue": Color(0.3, 0.5, 0.98), "yellow": Color(0.98, 0.85, 0.2), "grey": Color(0.55, 0.55, 0.58)}

var prompt: Label
var color := Color.WHITE
var x_frac := 0.5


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
	var c = stim.get("color", "grey")
	color = Settings.color_for(str(c), COLORS[str(c)] if COLORS.has(str(c)) else Color(str(c)))
	x_frac = clampf(float(stim.get("x_frac", 0.5)), 0.0, 1.0)
	prompt.text = str(stim.get("prompt", ""))
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var r := minf(size.x, size.y) * 0.22
	var x := clampf(x_frac * size.x, r + 8.0, size.x - r - 8.0)
	draw_circle(Vector2(x, size.y / 2.0), r, color)
