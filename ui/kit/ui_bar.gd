class_name UIBar
extends Control
## Thin rounded bar: reach bar, XP bar, time bar. value 0..1. `segments` > 0 draws
## a strip of equal segments instead (trial strip), coloured from `segment_colors`.

var value := 0.0
var fill := UIStyle.ACCENT
var track := UIStyle.BORDER
var segment_colors: Array = []


func _init(v: float = 0.0, c: Color = UIStyle.ACCENT, height_px: float = 8.0) -> void:
	value = v
	fill = c
	custom_minimum_size = Vector2(0, UIStyle.px(height_px))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(v: float) -> void:
	value = clampf(v, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var h := size.y
	var r := h / 2.0
	if not segment_colors.is_empty():
		var n := segment_colors.size()
		var gap := maxf(2.0, h * 0.5)
		var w := (size.x - gap * (n - 1)) / n
		for i in n:
			_pill(Rect2(i * (w + gap), 0, w, h), segment_colors[i], minf(r, w / 2.0))
		return
	_pill(Rect2(Vector2.ZERO, size), track, r)
	var fw := size.x * clampf(value, 0.0, 1.0)
	if fw > 0.5:
		_pill(Rect2(0, 0, maxf(fw, h), h), fill, r)


func _pill(rect: Rect2, c: Color, r: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(r))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
