extends RefCounted
## How-to-play pictures for Grid Recall (round 8, change 1, 15 Dec; words and
## pictures in mockup 9): grid_classic's grid drawn smaller, with its colours:
## squares lit in its amber, tapped squares in its blue-green.

const Grid := preload("res://presentations/spatial_span/grid_classic.gd")
const SHOWN_3 := [1, 5, 6]            # the 3 squares that light up on the 3 by 3 grid (cards 1 to 3)
const SHOWN_4 := [0, 6, 9, 11, 13]    # the 5 squares on the 4 by 4 grid (card 4)


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := Control.new()
	pic.custom_minimum_size.y = UIStyle.px(220)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grids := Grids.new()
	grids.set_anchors_preset(Control.PRESET_FULL_RECT)
	grids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grids.idle = Grid.IDLE
	match index:
		0:   # a 3 by 3 grid with 3 squares lit at once
			grids.frames = [_frame(3, SHOWN_3, Grid.LIT)]
		1:   # the same 3 squares, then the lights go off
			grids.frames = [_frame(3, SHOWN_3, Grid.LIT, "Lights on"), _frame(3, [], Grid.LIT, "Lights off")]
		2:   # the dark grid, with the 3 squares tapped
			grids.frames = [_frame(3, SHOWN_3, Grid.TAP)]
		_:   # a 4 by 4 grid with 5 squares lit
			grids.frames = [_frame(4, SHOWN_4, Grid.LIT)]
	pic.add_child(grids)
	return pic


static func _frame(n: int, squares: Array, colour: Color, caption: String = "") -> Dictionary:
	var colours := {}
	for i in squares:
		colours[int(i)] = colour
	return {"n": n, "colours": colours, "caption": caption}


class Grids extends Control:
	## Grids in a row as grid_classic draws them (its square sizes, gaps and corners,
	## scaled to fit), a chevron between two grids and a small caption under each.
	var frames: Array = []    # [{n, colours: {square index: colour}, caption}]
	var idle := UIStyle.SURFACE_HI

	func _draw() -> void:
		var font := get_theme_default_font()
		var fs := UIStyle.px(13)
		var cap_gap := float(UIStyle.px(6))
		var cap_h := 0.0
		for f in frames:
			if str(f.get("caption", "")) != "":
				cap_h = cap_gap + font.get_height(fs)
		var count := frames.size()
		var arrow_w := float(UIStyle.px(32)) if count > 1 else 0.0
		var side := minf(size.y - cap_h, (size.x - arrow_w * (count - 1)) / count)
		var x := (size.x - side * count - arrow_w * (count - 1)) / 2.0
		var y := (size.y - side - cap_h) / 2.0
		for i in count:
			var f: Dictionary = frames[i]
			_grid(Rect2(x, y, side, side), int(f["n"]), f["colours"])
			var cap := str(f.get("caption", ""))
			if cap != "":
				draw_string(font, Vector2(x, y + side + cap_gap + font.get_ascent(fs)), cap, HORIZONTAL_ALIGNMENT_CENTER, side, fs, UIStyle.MUTED)
			x += side
			if i < count - 1:
				_chevron(Vector2(x + arrow_w / 2.0, y + side / 2.0), arrow_w * 0.22)
				x += arrow_w

	func _grid(r: Rect2, n: int, colours: Dictionary) -> void:
		## grid_classic._build_grid: squares of 640 / n - 12 px (80 to 180) with 12 px
		## gaps and 14 px corners, here scaled down to the rect.
		var game_cell := float(clampi(int(640.0 / n) - 12, 80, 180))
		var k := r.size.x / (n * game_cell + (n - 1) * 12.0)
		var cell := game_cell * k
		var step := (game_cell + 12.0) * k
		var sb := StyleBoxFlat.new()
		sb.anti_aliasing = true
		sb.corner_detail = 10
		sb.set_corner_radius_all(maxi(2, int(round(UIStyle.px(14) * k))))
		for i in n * n:
			sb.bg_color = colours.get(i, idle)
			draw_style_box(sb, Rect2(r.position + Vector2(i % n, floorf(float(i) / n)) * step, Vector2(cell, cell)))

	func _chevron(c: Vector2, h: float) -> void:
		## UIIcon's chevron: a 2-unit line with round ends and corner, in MUTED.
		var w := h * 0.42
		var pts := PackedVector2Array([c + Vector2(-h * 0.5, -h), c + Vector2(h * 0.5, 0), c + Vector2(-h * 0.5, h)])
		draw_polyline(pts, UIStyle.MUTED, w, true)
		for p in pts:
			draw_circle(p, w / 2.0, UIStyle.MUTED, true, -1.0, true)
