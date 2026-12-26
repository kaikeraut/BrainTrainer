class_name GameTile
extends Control
## A game's picture on a dark rounded square (round 8, 15 Dec, mockup 1), drawn in
## code like UIIcon: no image files. The shapes sit on a 24-unit grid, y down,
## ported from build/mockups/r8/01_game_pictures_icons.py. The 24 units fill 72% of
## the tile and its corner is 28% of its size. Colour only where the game is about
## colour (Settings.STANDARD). Sizes are design px: 40 in list rows, 48 next to a
## title. A faded tile (a locked game) fades as one piece inside a CanvasGroup, so
## the round dots at line ends and Spatial Span's dark edge don't show through
## (mockup 2, note 3). Don't put modulate on a row that holds a faded tile (the
## tile would fade twice): fade the row's other parts on their own.
## Round 10 (16 Dec): the tile is tinted with its skill group's colour
## (UIStyle.GROUP_COLOR, the group of the game's main skill), and the picture's
## highlight is drawn in that colour instead of the app's teal.

const PICTURE := 0.72   # share of the tile the 24 units fill
const CORNER := 0.28    # corner radius as a share of the tile
const FADE := 0.55      # a locked game, like the rest of its row
const FEATHER := 1.25   # px of smoothing Godot 4.6 draws outside a smoothed line or dot (measured)
const TINT := 0.20      # how much of the group colour is in the tile (mockup: 20 % over the card)
const EDGE := 0.40      # and in its edge

var game := ""
var design := 40.0
var _painter: Node2D = null   # draws inside the CanvasGroup when faded
var _ci: CanvasItem = null    # the item being drawn on, during _paint only
var _o := Vector2.ZERO        # where unit (0, 0) is
var _s := 1.0                 # viewport px per unit

static var _pictures := {}    # game id -> its shapes, built once


static func make(task_id: String, design_px: float, faded: bool = false) -> Control:
	## The tile for a game id from tasks/manifest.json, design_px wide and high.
	var t := GameTile.new()
	t.game = task_id
	t.design = design_px
	var side := UIStyle.px(design_px)
	t.custom_minimum_size = Vector2(side, side)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if faded:
		var g := CanvasGroup.new()
		g.self_modulate = Color(1, 1, 1, FADE)
		var p := Node2D.new()
		p.draw.connect(t._paint.bind(p))
		g.add_child(p)
		t.add_child(g)
		t._painter = p
		t.resized.connect(p.queue_redraw)
	return t


func _draw() -> void:
	if _painter == null:
		_paint(self)


func _paint(ci: CanvasItem) -> void:
	## The tile and its picture on ci (this control, or the painter in the
	## CanvasGroup), in this control's coordinates.
	var side := minf(size.x, size.y)
	if side <= 0.0 or design <= 0.0:
		return
	var at := (size - Vector2(side, side)) / 2.0
	ci.draw_style_box(UIStyle.box(tile_color(game), roundf(design * CORNER), UIStyle.SURFACE.lerp(group_color(game), EDGE), 2), Rect2(at, Vector2(side, side)))
	var pic := side * roundf(design * PICTURE) / design   # whole px in the mockup: 29 in a 40 tile
	_s = pic / 24.0
	_o = at + Vector2.ONE * (side - pic) / 2.0
	_ci = ci
	for sh in _shapes(game):
		_shape(sh)
	_ci = null


func _at(p: Vector2) -> Vector2:
	return _o + p * _s


func _pts(pts: Array) -> PackedVector2Array:
	var v := PackedVector2Array()
	for p in pts:
		v.append(_at(p))
	return v


func _w(units: float) -> float:
	## A line's width in px, less the smoothing Godot adds outside it (FEATHER), so
	## it looks as wide as the mockup's line.
	return maxf(units * _s - FEATHER, 0.5)


func _r(units: float) -> float:
	## A dot's radius in px, less half the smoothing around it.
	return maxf(units * _s - FEATHER / 2.0, 0.5)


func _shape(sh: Array) -> void:
	match str(sh[0]):
		"line":   # [kind, points, colour, width, round ends and corners]
			var v := _pts(sh[1])
			var w := _w(sh[3])
			if sh[4]:
				# one piece per segment: draw_polyline joins corners with a point (the
				# 2 in Dual Task got a spike), the mockup's corners are round
				for i in v.size() - 1:
					_ci.draw_line(v[i], v[i + 1], sh[2], w, true)
				for q in v:
					_ci.draw_circle(q, w / 2.0, sh[2], true, -1.0, true)
			else:
				_ci.draw_polyline(v, sh[2], w, true)
		"arc":    # [kind, centre, radius, from degrees, to degrees, colour, width]
			var c := _at(sh[1])
			var r: float = sh[2] * _s
			var w := _w(sh[6])
			var a0 := deg_to_rad(sh[3])
			var a1 := deg_to_rad(sh[4])
			_ci.draw_arc(c, r, a0, a1, 48 if absf(a1 - a0) > PI else 32, sh[5], w, true)
			for a in [a0, a1]:   # draw_arc has square ends: round them
				_ci.draw_circle(c + Vector2.from_angle(a) * r, w / 2.0, sh[5], true, -1.0, true)
		"ring":   # [kind, centre, radius, colour, width]
			_ci.draw_arc(_at(sh[1]), sh[2] * _s, 0.0, TAU, 48, sh[3], _w(sh[4]), true)
		"dot":    # [kind, centre, radius, colour]
			_ci.draw_circle(_at(sh[1]), _r(sh[2]), sh[3], true, -1.0, true)
		"poly":   # [kind, points, colour]
			# a filled polygon has no smooth edge: fill it a little smaller and trace
			# that with a 1 px smoothed line, which reaches out to the true edge
			var v := _pts(sh[1])
			var inner := Geometry2D.offset_polygon(v, -(FEATHER / 2.0 + 0.5), Geometry2D.JOIN_MITER)
			if not inner.is_empty():
				v = inner[0]
			_ci.draw_colored_polygon(v, sh[2])
			var loop := PackedVector2Array([(v[0] + v[1]) / 2.0])   # start mid-edge: no notch at a corner
			for i in range(1, v.size()):
				loop.append(v[i])
			loop.append(v[0])
			loop.append(loop[0])
			_ci.draw_polyline(loop, sh[2], 1.0, true)
		"rect":   # [kind, Rect2, corner radius, fill]
			var sb := StyleBoxFlat.new()
			sb.bg_color = sh[3]
			sb.set_corner_radius_all(roundi(sh[2] * _s))
			sb.anti_aliasing = true
			var r: Rect2 = sh[1]
			_ci.draw_style_box(sb, Rect2(_at(r.position), r.size * _s))
		"frame":  # [kind, Rect2, corner radius, colour, width]: on the edge, like an SVG stroke
			# a closed line around the rounded corners (a StyleBoxFlat border sits inside
			# the edge and has whole-px widths, so Dual Task's middle line poked out)
			var r: Rect2 = sh[1]
			var rad: float = sh[2]
			var v := PackedVector2Array([_at(Vector2(r.get_center().x, r.position.y))])
			var corners := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
			for k in 4:
				for j in 9:   # each corner a quarter turn, clockwise from the top right
					v.append(_at(corners[k] + Vector2.from_angle(deg_to_rad(-90.0 + 90.0 * k + 11.25 * j)) * rad))
			v.append(v[0])
			_ci.draw_polyline(v, sh[3], _w(sh[4]), true)


# ---------------- the 14 pictures ----------------

static func _shapes(id: String) -> Array:
	if not _pictures.has(id):
		_pictures[id] = _build(id)
	return _pictures[id]


static func group_color(id: String) -> Color:
	## The colour of the game's skill group: the group of its main skill (targets.primary[0]).
	var spec := Tasks.get_spec(id)
	if spec == null:
		return UIStyle.ACCENT
	return UIStyle.GROUP_COLOR.get(SkillView.group_name(SkillView.first_skill(spec)), UIStyle.ACCENT)


static func tile_color(id: String) -> Color:
	return UIStyle.SURFACE.lerp(group_color(id), TINT)


static func _l(pts: Array, c: Color, w: float, round_corners := true) -> Array:
	return ["line", pts, c, w, round_corners]


static func _head(tip: Vector2, ang: float, length: float, half: float) -> Array:
	## A filled arrowhead with its tip at tip, pointing along ang (degrees, y down).
	var d := Vector2.from_angle(deg_to_rad(ang))
	var b := tip - d * length
	var n := Vector2(-d.y, d.x)
	return [tip, b + n * half, b - n * half]


static func _arc_arrow(out: Array, c: Vector2, r: float, a0: float, tip: float, col: Color) -> void:
	## An arc from a0 ending in an arrowhead whose tip sits on the circle at tip
	## (degrees, clockwise). The head is aimed from its back point to its tip, both
	## on the circle, and the arc stops 3.2 degrees past the back, inside the head.
	var d := rad_to_deg(2.0 * asin(3.0 / (2.0 * r)))
	var back := tip - d
	var t := c + Vector2.from_angle(deg_to_rad(tip)) * r
	var b := c + Vector2.from_angle(deg_to_rad(back)) * r
	var u := (t - b) / 3.0
	var n := Vector2(-u.y, u.x)
	out.append(["arc", c, r, a0, back + minf(3.2, d / 2.0), col, 1.6])
	out.append(["poly", [t, b + n * 2.4, b - n * 2.4], col])


static func _cells(out: Array, n: int, cell: float, gap: float, lit: Array, lit_c: Color, rad: float) -> float:
	## An n x n grid of squares, centred; the ones in lit (Vector2i column, row) in lit_c.
	var start := (24.0 - (n * cell + (n - 1) * gap)) / 2.0
	var dim := Color(UIStyle.MUTED, 0.30)
	for r in n:
		for c in n:
			var fill := lit_c if lit.has(Vector2i(c, r)) else dim
			out.append(["rect", Rect2(start + c * (cell + gap), start + r * (cell + gap), cell, cell), rad, fill])
	return start


static func _build(id: String) -> Array:
	var text := UIStyle.TEXT
	var muted := UIStyle.MUTED
	var accent := group_color(id)   # round 10: the highlight in the group's colour
	var std: Dictionary = Settings.STANDARD
	var out: Array = []
	match id:
		"spatial_span":
			# squares light up one after another: a path through three lit squares
			var s := _cells(out, 3, 5.6, 1.6, [Vector2i(0, 2), Vector2i(1, 0), Vector2i(2, 1)], accent, 1.3)
			var p1 := Vector2(s + 2.8, s + 2.8 + 7.2 * 2)
			var p2 := Vector2(s + 2.8 + 7.2, s + 2.8)
			var tip := Vector2(s + 2.8 + 7.2 * 2, s + 2.8 + 7.2) + Vector2(1.2, 1.2)
			var back := tip - Vector2.from_angle(deg_to_rad(45.0)) * 2.8
			var head := _head(tip, 45.0, 2.8, 2.0)
			# first a dark edge in the tile colour, so the white path stands out on the lit squares
			var edge := tile_color(id)
			out.append(_l([p1, p2, back], edge, 2.9))
			out.append(["dot", p1, 1.95, edge])
			out.append(_l(head + [head[0]], edge, 0.9))
			out.append(_l([p1, p2, back], text, 2.0))
			out.append(["dot", p1, 1.5, text])
			out.append(["poly", head, text])
		"grid_recall":
			# many squares lit at once on a bigger grid, no path
			_cells(out, 4, 4.4, 1.2, [Vector2i(1, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 3)], accent, 1.1)
		"dual_nback":
			# nine places, one square lit in a colour
			_cells(out, 3, 5.6, 1.6, [Vector2i(2, 0)], std["yellow"], 1.3)
		"pair_association":
			# a symbol and its word: the symbol above, the word "dog" below
			var loop: Array = []
			for i in 65:
				loop.append(Vector2(12.0 + 4.8 * sin(TAU * i / 64.0), 5.6 + 2.6 * sin(2.0 * TAU * i / 64.0)))
			out.append(_l(loop, accent, 1.6, false))
			out.append(["ring", Vector2(5.0, 15.8), 2.2, text, 1.6])
			out.append(_l([Vector2(7.2, 10.96), Vector2(7.2, 18.0)], text, 1.6))
			out.append(["ring", Vector2(12.0, 15.8), 2.2, text, 1.6])
			out.append(["ring", Vector2(19.0, 15.8), 2.2, text, 1.6])
			out.append(_l([Vector2(21.2, 13.6), Vector2(21.2, 18.88)], text, 1.6))
			out.append(["arc", Vector2(19.0, 18.88), 2.2, 0.0, 140.0, text, 1.6])
		"word_recall":
			# v2 item 2: three words to remember, the middle one picked back with a tick
			var dimc := Color(UIStyle.MUTED, 0.30)
			out.append(["rect", Rect2(3.0, 3.5, 13.0, 4.6), 1.4, dimc])
			out.append(["rect", Rect2(3.0, 9.7, 13.0, 4.6), 1.4, accent])
			out.append(["rect", Rect2(3.0, 15.9, 13.0, 4.6), 1.4, dimc])
			out.append(_l([Vector2(17.6, 12.2), Vector2(19.2, 13.9), Vector2(22.0, 10.2)], text, 1.6))
		"pair_review":
			# v2 item 3: the pairs come back again and again: a loop of two arrows
			out.append(_l([Vector2(4.0, 12.6), Vector2(4.0, 9.0)], accent, 2.0))
			out.append(["arc", Vector2(7.0, 9.0), 3.0, 180.0, 270.0, accent, 2.0])
			out.append(_l([Vector2(7.0, 6.0), Vector2(17.8, 6.0)], accent, 2.0))
			out.append(["poly", _head(Vector2(20.6, 6.0), 0.0, 3.0, 2.4), accent])
			out.append(_l([Vector2(20.0, 11.4), Vector2(20.0, 15.0)], text, 2.0))
			out.append(["arc", Vector2(17.0, 15.0), 3.0, 0.0, 90.0, text, 2.0])
			out.append(_l([Vector2(17.0, 18.0), Vector2(6.2, 18.0)], text, 2.0))
			out.append(["poly", _head(Vector2(3.4, 18.0), 180.0, 3.0, 2.4), text])
		"flip_match":
			for x in [7, 17]:
				var ink := text if x == 7 else accent
				out.append(_l([Vector2(x-4,5), Vector2(x+4,5), Vector2(x+4,19), Vector2(x-4,19), Vector2(x-4,5)], ink, 1.6))
				out.append(["dot", Vector2(x,12), 2.1, ink])
		"group_it":
			for x in [7, 17]:
				var ink := text if x == 7 else accent
				out.append(["rect", Rect2(x-4, 12, 8, 8), 2.0, ink])
				out.append(["dot", Vector2(x, 6), 3.0, ink])
		"vocabulary":
			for side in [-1, 1]:
				out.append(_l([Vector2(12,7),Vector2(12+side*4,5),Vector2(12+side*9,5),Vector2(12+side*9,17),Vector2(12+side*4,17),Vector2(12,19),Vector2(12,7)], text if side < 0 else accent, 1.8))
		"analogical_reasoning":
			for y in [7,17]:
				out.append(["dot", Vector2(5,y), 2.5, text])
				out.append(_l([Vector2(10,y),Vector2(20,y)], accent, 2))
				out.append(_l([Vector2(16,y-4),Vector2(20,y),Vector2(16,y+4)], accent, 2))
		"route_planner":
			for x in 3:
				for y in 3:
					out.append(["rect", Rect2(3+6*x, 3+6*y, 4, 4), 1.0, text])
			out.append(_l([Vector2(5,17), Vector2(5,11), Vector2(11,11), Vector2(11,5), Vector2(17,5)], accent, 2.0))
			out.append(["dot", Vector2(5,17), 2.0, text])
			out.append(["dot", Vector2(17,5), 2.0, accent])
		"deductive_reasoning", "quantitative_reasoning", "logical_reasoning", "tower_planning", "verbal_fluency", "prospective_memory", "spaced_grid_recall", "number_patterns":
			for i in 3:
				out.append(["rect", Rect2(3 + 7*i, 15 - 5*i, 4, 5 + 5*i), 1.0, text if i == 2 else accent])
		"number_estimation":
			for pos in [Vector2(5,7), Vector2(12,4), Vector2(18,10), Vector2(10,13), Vector2(5,19), Vector2(16,19)]:
				out.append(["dot", pos, 2.2, accent if pos.x > 9 else text])
		"shown_picture":
			out.append(["poly", _head(Vector2(12, 10), 0.0, 5.0, 3.0), accent])
			out.append(["poly", _head(Vector2(12, 18), 180.0, 5.0, 3.0), text])
		"missing_picture":
			out.append(["circle", Vector2(12, 12), 7.0, text, 1.6])
			out.append(["dot", Vector2(12, 12), 2.0, accent])
		"names_faces":
			for x in [7, 17]:
				var ink := text if x == 7 else accent
				out.append(["dot", Vector2(x, 8), 3.3, ink])
				out.append(["arc", Vector2(x, 18), 4.4, 180.0, 360.0, ink, 2.0])
		"reading":
			# Open book with a shared spine and three lines on each page.
			for side in [-1, 1]:
				var edge: float = 12.0 + 9.0 * side
				out.append(_l([Vector2(12, 6), Vector2(edge, 4), Vector2(edge, 18), Vector2(12, 20)], text, 1.6))
				for y in [9, 12, 15]:
					out.append(_l([Vector2(12 + 2 * side, y), Vector2(12 + 7 * side, y - 1)], accent, 1.3))
			out.append(_l([Vector2(12, 6), Vector2(12, 20)], text, 1.6))
		"listening":
			# v2 item 4: headphones, the band over the head and two ear cups
			out.append(["arc", Vector2(12.0, 13.0), 7.6, 180.0, 360.0, text, 2.0])
			out.append(_l([Vector2(4.4, 13.0), Vector2(4.4, 14.6)], text, 2.0))
			out.append(_l([Vector2(19.6, 13.0), Vector2(19.6, 14.6)], text, 2.0))
			out.append(["poly", [Vector2(3.0, 14.2), Vector2(7.8, 14.2), Vector2(7.8, 20.2), Vector2(3.0, 20.2)], accent])
			out.append(["poly", [Vector2(16.2, 14.2), Vector2(21.0, 14.2), Vector2(21.0, 20.2), Vector2(16.2, 20.2)], accent])
		"vigilance_stream":
			# letters go by (K, T): tap only for the X
			out.append(_l([Vector2(2.5, 9.0), Vector2(2.5, 15.0)], muted, 1.6))
			out.append(_l([Vector2(5.5, 9.0), Vector2(2.7, 12.0), Vector2(5.5, 15.0)], muted, 1.6))
			out.append(_l([Vector2(8.2, 9.0), Vector2(11.6, 9.0)], muted, 1.6))
			out.append(_l([Vector2(9.9, 9.0), Vector2(9.9, 15.0)], muted, 1.6))
			out.append(_l([Vector2(14.3, 8.0), Vector2(21.3, 16.0)], accent, 2.0))
			out.append(_l([Vector2(21.3, 8.0), Vector2(14.3, 16.0)], accent, 2.0))
		"flanker_search":
			# a row of arrows, the middle one pointing the other way
			var x0 := (24.0 - (5 * 3.3 + 4 * 1.2)) / 2.0
			for i in 5:
				var x := x0 + i * 4.5
				if i == 2:
					out.append(["poly", [Vector2(x, 8.4), Vector2(x + 3.3, 12.0), Vector2(x, 15.6)], accent])
				else:
					out.append(["poly", [Vector2(x + 3.3, 8.4), Vector2(x, 12.0), Vector2(x + 3.3, 15.6)], muted])
		"symbol_coding":
			# a symbol and the digit it stands for: diamond, arrow, 3
			out.append(_l([Vector2(5.3, 8.0), Vector2(8.7, 12.0), Vector2(5.3, 16.0), Vector2(1.9, 12.0), Vector2(5.3, 8.0)], accent, 2.0))
			out.append(_l([Vector2(11.5, 12.0), Vector2(13.0, 12.0)], muted, 1.6))
			out.append(["poly", _head(Vector2(15.2, 12.0), 0.0, 2.2, 1.8), muted])
			out.append(["arc", Vector2(19.3, 10.0), 2.0, 200.0, 450.0, text, 2.0])
			out.append(["arc", Vector2(19.3, 13.76), 2.24, 270.0, 520.0, text, 2.0])
		"choice_reaction":
			# a coloured circle, then the button of the same colour
			out.append(["dot", Vector2(12.0, 6.9), 4.8, std["green"]])
			out.append(["rect", Rect2(2.0, 15.1, 4.4, 4.4), 1.2, std["red"]])
			out.append(["rect", Rect2(9.8, 15.1, 4.4, 4.4), 1.2, std["green"]])
			out.append(["rect", Rect2(17.6, 15.1, 4.4, 4.4), 1.2, std["blue"]])
			out.append(["frame", Rect2(8.1, 13.4, 7.8, 7.8), 2.9, text, 1.4])
		"stroop_gonogo":
			# the word RED written in blue ink
			var ink: Color = std["blue"]
			out.append(_l([Vector2(2.8, 16.6), Vector2(2.8, 7.4), Vector2(4.6, 7.4)], ink, 2.0))
			out.append(["arc", Vector2(4.6, 9.7), 2.3, -90.0, 90.0, ink, 2.0])
			out.append(_l([Vector2(4.6, 12.0), Vector2(2.8, 12.0)], ink, 2.0))
			out.append(_l([Vector2(4.4, 12.0), Vector2(7.0, 16.6)], ink, 2.0))
			out.append(_l([Vector2(13.6, 7.4), Vector2(10.0, 7.4), Vector2(10.0, 16.6), Vector2(13.6, 16.6)], ink, 2.0))
			out.append(_l([Vector2(10.0, 12.0), Vector2(12.8, 12.0)], ink, 2.0))
			out.append(_l([Vector2(16.6, 7.4), Vector2(16.6, 16.6)], ink, 2.0))
			out.append(["arc", Vector2(16.6, 12.0), 4.6, -90.0, 90.0, ink, 2.0])
		"rule_switch":
			# a red circle and a blue square with turning arrows: the rule keeps switching
			out.append(["dot", Vector2(7.3, 7.3), 4.0, std["red"]])
			out.append(["rect", Rect2(12.9, 12.9, 7.8, 7.8), 1.6, std["blue"]])
			_arc_arrow(out, Vector2(12.0, 12.0), 9.0, -72.0, -14.0, text)
			_arc_arrow(out, Vector2(12.0, 12.0), 9.0, 108.0, 166.0, text)
		"mental_rotation":
			# an L-shaped block and a turning arrow
			for p in [Vector2(7.7, 8.15), Vector2(7.7, 12.25), Vector2(7.7, 16.35), Vector2(11.8, 16.35)]:
				out.append(["rect", Rect2(p, Vector2(3.5, 3.5)), 0.8, accent])
			_arc_arrow(out, Vector2(11.5, 14.0), 9.4, 160.0, 388.0, text)
		"number_sprint":
			# plus, minus, times and divide
			out.append(_l([Vector2(6.6, 4.0), Vector2(6.6, 10.0)], text, 2.0))
			out.append(_l([Vector2(3.6, 7.0), Vector2(9.6, 7.0)], text, 2.0))
			out.append(_l([Vector2(14.4, 7.0), Vector2(20.4, 7.0)], text, 2.0))
			out.append(_l([Vector2(4.48, 14.88), Vector2(8.72, 19.12)], text, 2.0))
			out.append(_l([Vector2(8.72, 14.88), Vector2(4.48, 19.12)], text, 2.0))
			out.append(_l([Vector2(14.4, 17.0), Vector2(20.4, 17.0)], text, 2.0))
			out.append(["dot", Vector2(17.4, 13.8), 1.2, text])
			out.append(["dot", Vector2(17.4, 20.2), 1.2, text])
		"matrix_completion":
			# a 3 x 3 pattern of shapes, the last one missing (a question mark)
			for r in 3:
				for c in 3:
					var m := Vector2(5.0 + 7.0 * c, 5.0 + 7.0 * r)
					if c == 2 and r == 2:
						var top := m + Vector2(0.0, -1.8)
						out.append(["arc", top, 1.5, 180.0, 405.0, accent, 1.6])
						out.append(_l([top + Vector2.from_angle(deg_to_rad(405.0)) * 1.5, m + Vector2(0.0, 0.1)], accent, 1.6))
						out.append(["dot", m + Vector2(0.0, 2.9), 0.8, accent])
					elif c == 0:
						out.append(["dot", m, 2.0, text])
					elif c == 1:
						out.append(["poly", [m + Vector2(-2.2, 1.9), m + Vector2(0.0, -2.1), m + Vector2(2.2, 1.9)], text])
					else:
						out.append(["rect", Rect2(m - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), 0.5, text])
		"dual_task":
			# a letter in the top half and a digit in the bottom half
			out.append(["frame", Rect2(5.0, 2.2, 14.0, 19.6), 2.6, muted, 1.4])
			out.append(_l([Vector2(5.0, 12.0), Vector2(19.0, 12.0)], muted, 1.4))
			out.append(_l([Vector2(13.9, 4.6), Vector2(10.1, 4.6), Vector2(10.1, 9.6), Vector2(13.9, 9.6)], text, 1.6))
			out.append(_l([Vector2(10.1, 7.1), Vector2(13.2, 7.1)], text, 1.6))
			out.append(["arc", Vector2(12.0, 15.95), 1.55, 195.0, 378.0, accent, 1.6])
			out.append(_l([Vector2(13.47, 16.43), Vector2(10.45, 19.4), Vector2(13.55, 19.4)], accent, 1.6))
	return out
