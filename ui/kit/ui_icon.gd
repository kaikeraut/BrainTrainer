class_name UIIcon
extends Control
## Line icons drawn in code on a 24-unit grid (no image assets): round caps and
## joins, 2-unit strokes, like the mockup icons. kind: home, profile, reports,
## settings, play, flame, check, close, clock, arrow_up, arrow_down, info, star,
## back, chevron, target, shield, lock, sparkle, minus, trend_up, trend_same, trend_down,
## headphones, volume (v2 item 4, Listening).

var kind := "home"
var color := UIStyle.TEXT
var weight := 2.0


func _init(k: String = "home", c: Color = UIStyle.TEXT, size_px: float = 24.0) -> void:
	kind = k
	color = c
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_color(c: Color) -> void:
	color = c
	queue_redraw()


func _p(x: float, y: float) -> Vector2:
	var s := minf(size.x, size.y) / 24.0
	return (size - Vector2(24, 24) * s) / 2.0 + Vector2(x, y) * s


func _w() -> float:
	return weight * minf(size.x, size.y) / 24.0


func _line(pts: Array) -> void:
	var v := PackedVector2Array()
	for p in pts:
		v.append(_p(p[0], p[1]))
	draw_polyline(v, color, _w(), true)
	for q in v:
		draw_circle(q, _w() / 2.0, color, true, -1.0, true)


func _ring(cx: float, cy: float, r: float, from_deg := 0.0, to_deg := 360.0) -> void:
	var s := minf(size.x, size.y) / 24.0
	draw_arc(_p(cx, cy), r * s, deg_to_rad(from_deg), deg_to_rad(to_deg), 48, color, _w(), true)


func _dot(cx: float, cy: float, r: float) -> void:
	var s := minf(size.x, size.y) / 24.0
	draw_circle(_p(cx, cy), r * s, color, true, -1.0, true)


func _fill(pts: Array) -> void:
	var v := PackedVector2Array()
	for p in pts:
		v.append(_p(p[0], p[1]))
	draw_colored_polygon(v, color)


func _draw() -> void:
	match kind:
		"camera":
			_line([[3, 7], [7, 7], [9, 4], [15, 4], [17, 7], [21, 7], [21, 20], [3, 20], [3, 7]])
			_ring(12, 13, 4)
		"home":
			_line([[3.5, 11], [12, 4], [20.5, 11]])
			_line([[6, 9.5], [6, 20], [18, 20], [18, 9.5]])
			_line([[10, 20], [10, 14.5], [14, 14.5], [14, 20]])
		"profile":
			_ring(12, 8, 4)
			_ring(12, 21.5, 8, 200, 340)
		"reports":
			_line([[5, 20], [5, 13]])
			_line([[12, 20], [12, 5]])
			_line([[19, 20], [19, 9]])
		"breathe":
			_line([[3, 8], [13, 8]])
			_ring(13, 5, 3, -180, 90)
			_line([[2, 12], [19, 12]])
			_ring(19, 9, 3, -130, 90)
			_line([[4, 16], [13, 16]])
			_ring(13, 19, 3, -90, 180)
		"box_breath":
			_line([[4,4],[20,4],[20,20],[4,20],[4,4]])
			_dot(12, 4, 2.5)
		"sigh_breath":
			_ring(12, 12, 9)
			_dot(12, 12, 5)
		"settings":
			_ring(12, 12, 3)
			_ring(12, 12, 7.2)
			for i in 8:
				var a := deg_to_rad(22.5 + 45.0 * i)
				_line([[12 + 8.6 * cos(a), 12 + 8.6 * sin(a)], [12 + 10 * cos(a), 12 + 10 * sin(a)]])
		"play":
			_fill([[8, 5], [19.5, 12], [8, 19]])
		"flame":
			_fill([[12, 2.5], [15.5, 7.5], [18, 11.5], [18.5, 15], [17, 18.5], [14, 21], [10, 21], [7, 18.5], [5.5, 15], [6.5, 11.5], [8.5, 13.5], [9.5, 9.5]])
		"check":
			_line([[5, 12.5], [10, 17.5], [19, 7]])
		"close":
			_line([[6, 6], [18, 18]])
			_line([[18, 6], [6, 18]])
		"dot":
			_dot(12, 12, 6)
		"minus":
			_line([[6, 12], [18, 12]])
		"clock":
			_ring(12, 12, 8.5)
			_line([[12, 7.5], [12, 12], [15.5, 14]])
		"arrow_up":
			_line([[12, 19], [12, 5]])
			_line([[6, 11], [12, 5], [18, 11]])
		"arrow_down":
			_line([[12, 5], [12, 19]])
			_line([[6, 13], [12, 19], [18, 13]])
		"trend_up":   # round 9: Your skills' arrows (since 2 weeks ago)
			_line([[7, 17], [17, 7]])
			_line([[8, 7], [17, 7], [17, 16]])
		"trend_same":
			_line([[5, 12], [19, 12]])
			_line([[13, 6], [19, 12], [13, 18]])
		"trend_down":
			_line([[7, 7], [17, 17]])
			_line([[17, 8], [17, 17], [8, 17]])
		"info":
			_ring(12, 12, 9)
			_line([[12, 11], [12, 16.5]])
			_dot(12, 7.6, 1.3)
		"star":
			var pts: Array = []
			for i in 10:
				var a := deg_to_rad(-90.0 + 36.0 * i)
				var r := 9.5 if i % 2 == 0 else 4.2
				pts.append([12 + r * cos(a), 12.5 + r * sin(a)])
			_fill(pts)
		"sparkle":
			_fill([[12, 2.5], [14, 10], [21.5, 12], [14, 14], [12, 21.5], [10, 14], [2.5, 12], [10, 10]])
		"back":
			_line([[15, 5], [8, 12], [15, 19]])
		"chevron":
			_line([[9, 5], [16, 12], [9, 19]])
		"chevron_down":
			_line([[5, 9], [12, 16], [19, 9]])
		"target":
			_ring(12, 12, 9)
			_ring(12, 12, 5)
			_dot(12, 12, 1.6)
		"shield":
			_line([[12, 3], [19.5, 6], [19.5, 11.5], [17.5, 16.5], [12, 21], [6.5, 16.5], [4.5, 11.5], [4.5, 6], [12, 3]])
		"lock":
			_line([[6, 11], [18, 11], [18, 20], [6, 20], [6, 11]])
			_ring(12, 11, 4, 180, 360)
		"headphones":   # v2 item 4: the band over the head and two ear cups
			_ring(12, 13.5, 8, 180, 360)
			_fill([[3, 14], [8, 14], [8, 20.5], [3, 20.5]])
			_fill([[16, 14], [21, 14], [21, 20.5], [16, 20.5]])
		"volume":   # v2 item 4: a speaker and two sound waves
			_fill([[3, 9.5], [7, 9.5], [12, 5], [12, 19], [7, 14.5], [3, 14.5]])
			_ring(13, 12, 4, -45, 45)
			_ring(13, 12, 8, -45, 45)
		_:
			_ring(12, 12, 8)
