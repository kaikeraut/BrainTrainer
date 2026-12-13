class_name UISwitch
extends Button
## On/off switch drawn in code (52 x 32 mockup px). Emits `toggled` like any
## toggle button; the knob slides to the right and the track turns teal when on.


func _init() -> void:
	toggle_mode = true
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(UIStyle.px(52), UIStyle.px(32))
	toggled.connect(func(_on): queue_redraw())
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


func _draw() -> void:
	var on := button_pressed
	var h := size.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIStyle.ACCENT if on else UIStyle.BORDER
	sb.set_corner_radius_all(int(h / 2.0))
	sb.anti_aliasing = true
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var r := h / 2.0 - UIStyle.px(4)
	var cx := size.x - h / 2.0 if on else h / 2.0
	draw_circle(Vector2(cx, h / 2.0), r, UIStyle.ON_ACCENT if on else UIStyle.MUTED, true, -1.0, true)
