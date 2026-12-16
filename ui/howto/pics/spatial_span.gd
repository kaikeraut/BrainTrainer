extends RefCounted
## Spatial Span's how-to-play pictures (round 8, 15 Dec, mockup 9), drawn like the
## game (presentations/spatial_span/grid_classic.gd): dark rounded squares, lit
## ones amber, a tapped one accent, with the game's sizes for a 3 or 4 wide grid.
## Card 1: a 3 by 3 grid with one square lit. Card 2: 3 squares marked 1, 2, 3 in
## the order they lit. Card 3: the dark grid, square 1 being tapped. Card 4: a 4 by 4
## grid with 4 squares marked 1 to 4.

const IDLE := UIStyle.SURFACE_HI   # grid_classic.gd's colours
const LIT := UIStyle.PROGRESS
const TAP := UIStyle.ACCENT

const ROWS := [
	{"n": 3, "cells": [6], "numbers": false},
	{"n": 3, "cells": [6, 1, 5], "numbers": true},
	{"n": 3, "cells": [6], "numbers": true, "tap": true},
	{"n": 4, "cells": [4, 2, 11, 13], "numbers": true},
]


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var row: Dictionary = ROWS[clampi(index, 0, 3)]
	var g := Grid.new()
	g.n = int(row["n"])
	g.cells = row["cells"]
	g.numbers = bool(row["numbers"])
	g.tap = bool(row.get("tap", false))
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.add_child(g)
	return pic


class Grid extends Control:
	## An n by n grid at most 200 px across. The game's cell size (640 / n - 12,
	## 80 to 180), 12 px gaps and 14 px corners, scaled down as one piece.
	var n := 3
	var cells: Array = []
	var numbers := false
	var tap := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cell_g := float(clampi(int(640.0 / n) - 12, 80, 180))
		var full := n * cell_g + (n - 1) * 12.0
		var side := minf(UIStyle.px(200), minf(size.x, size.y))
		var k := side / full
		var cell := cell_g * k
		var gap := 12.0 * k
		var o := (size - Vector2(side, side)) / 2.0
		var font := UIStyle.bold_font()
		var fs := int(round(cell * 0.42))
		for i in n * n:
			var r := Rect2(o + Vector2(i % n, int(i / float(n))) * (cell + gap), Vector2(cell, cell))
			var at := cells.find(i)
			var bg := IDLE
			if at >= 0:
				bg = TAP if tap else LIT
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.set_corner_radius_all(int(round(UIStyle.px(14) * k)))
			sb.corner_detail = 10
			sb.anti_aliasing = true
			draw_style_box(sb, r)
			if at >= 0 and numbers:
				var fg := UIStyle.ON_ACCENT if tap else PresentationBase.text_on(LIT)
				var base := r.get_center().y + fs * 0.36
				draw_string(font, Vector2(r.position.x, base), str(at + 1), HORIZONTAL_ALIGNMENT_CENTER, cell, fs, fg)
			if at >= 0 and tap:
				# the finger's ring on the square being tapped
				draw_arc(r.get_center(), cell * 0.36, 0.0, TAU, 48, UIStyle.TEXT, maxf(2.0, cell * 0.05), true)
