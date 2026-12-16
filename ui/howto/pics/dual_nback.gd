extends RefCounted
## Dual N-Back's how-to-play pictures (round 8, 15 Dec, mockup 6), drawn like the
## game (presentations/stimuli/nback.gd): 9 dark squares, one of them in a colour.
## Card 1: the grid with one square lit. Cards 2 to 4: the last squares in a row,
## "2 back", "1 back", "Now" (mockup 6, choice A), and the Position and Colour
## buttons with the right ones lit. ctx.steps (default 2) sets how far back.

const NBack := preload("res://presentations/stimuli/nback.gd")
const CELL := Color(0.2, 0.23, 0.3)   # nback.gd's empty square, #333B4D
const MAX_STEPS := 5

# Cards 2 to 4: [place 0-8, colour in NBack.PALETTE] of the square "n back", the
# squares after it (farthest first; with 2 steps only the last is shown, as in the
# mockup) and "Now". None of the squares between matches "Now" in place or colour.
const ROWS := [
	{},
	{"text": "Same place as %d back", "first": [0, 0], "between": [[6, 5], [2, 4], [8, 3], [4, 2]], "now": [0, 1], "lit": ["Position"]},
	{"text": "Same colour as %d back", "first": [8, 3], "between": [[7, 1], [0, 4], [5, 2], [1, 0]], "now": [3, 3], "lit": ["Colour"]},
	{"text": "Same place and same colour", "first": [4, 4], "between": [[8, 5], [0, 2], [6, 0], [2, 1]], "now": [4, 4], "lit": ["Position", "Colour"]},
]


static func make(index: int, ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	if index <= 0:
		var one := Grids.new()
		one.frames = [[0, 0]]   # mockup 6, card 1: top left, red
		one.max_side = 200.0
		one.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.add_child(one)
		return pic
	var steps := clampi(int(ctx.get("steps", 2)), 1, MAX_STEPS)
	var row: Dictionary = ROWS[mini(index, 3)]
	var frames: Array = [row["first"]]
	var between: Array = row["between"]
	frames.append_array(between.slice(between.size() - (steps - 1)))
	frames.append(row["now"])
	var labels: Array = []
	for i in steps:
		labels.append("%d back" % (steps - i))
	labels.append("Now")
	var col := HowToPictures.column(pic, 12)
	var text := str(row["text"])
	col.add_child(HowToPictures.match_label(text % steps if text.contains("%d") else text))
	var g := Grids.new()
	g.frames = frames
	g.labels = labels
	g.max_side = 84.0
	col.add_child(g)
	col.add_child(HowToPictures.keys(["Position", "Colour"], row["lit"]))
	return pic


class Grids extends Control:
	## A row of 3 by 3 grids (frames: [place, colour]), each with an optional label
	## under it; the last label is "Now" in accent. Squares keep the game's look at
	## any size: gaps 3% and the coloured square 9% of a cell in from its edges.
	var frames: Array = []
	var labels: Array = []
	var max_side := 84.0   # design px

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := UIStyle.px(max_side)
		if not labels.is_empty():
			h += UIStyle.px(6) + int(UIStyle.regular_font().get_height(UIStyle.px(13)))
		custom_minimum_size = Vector2(0, h)

	func _draw() -> void:
		var k := frames.size()
		if k == 0:
			return
		var gap := float(UIStyle.px(14 if k <= 3 else 10))
		var label_size := UIStyle.px(13)
		var label_h := 0.0
		if not labels.is_empty():
			label_h = UIStyle.px(6) + UIStyle.regular_font().get_height(label_size)
		var side := minf(UIStyle.px(max_side), minf((size.x - (k - 1) * gap) / k, size.y - label_h))
		if side < UIStyle.px(60) and not labels.is_empty():
			label_size = UIStyle.px(11)
		var x0 := (size.x - (k * side + (k - 1) * gap)) / 2.0
		var y0 := (size.y - (side + label_h)) / 2.0
		for f in k:
			var x := x0 + f * (side + gap)
			var fr: Array = frames[f]
			_grid(Vector2(x, y0), side, int(fr[0]), NBack.PALETTE[int(fr[1]) % NBack.PALETTE.size()])
			if f < labels.size():
				var now := f == k - 1
				var font := UIStyle.bold_font() if now else UIStyle.regular_font()
				var base := y0 + side + UIStyle.px(6) + font.get_ascent(label_size)
				draw_string(font, Vector2(x - gap / 2.0, base), str(labels[f]), HORIZONTAL_ALIGNMENT_CENTER, side + gap, label_size, UIStyle.ACCENT if now else UIStyle.MUTED)

	func _grid(at: Vector2, side: float, place: int, color: Color) -> void:
		var cell := side / 3.0
		for i in 9:
			var o := at + Vector2(i % 3, int(i / 3.0)) * cell
			draw_rect(Rect2(o + Vector2.ONE * cell * 0.03, Vector2.ONE * cell * 0.94), CELL, true)
		if place >= 0:
			var o := at + Vector2(place % 3, int(place / 3.0)) * cell
			draw_rect(Rect2(o + Vector2.ONE * cell * 0.09, Vector2.ONE * cell * 0.82), color, true)
