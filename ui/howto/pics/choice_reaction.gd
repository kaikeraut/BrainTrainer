extends RefCounted
## Choice Reaction's how-to-play pictures (round 8, 15 Dec, mockup 9), drawn like
## the game: the circle (presentations/stimuli/blob.gd) in a dark screen, and the
## coloured buttons below (choice_card.gd's tiles, 48 px here).
## Card 1: an empty screen, then a red circle. Card 2: a red circle, RED lit green.
## Card 3: an empty screen over RED and GREEN. Card 4: RED, GREEN and BLUE, a ring
## on BLUE and "New colour: BLUE" (mockup 8).

const LABELS := {"red": "RED", "green": "GREEN", "blue": "BLUE", "yellow": "YELLOW"}


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var col := HowToPictures.column(pic, 12)
	var screens := Screens.new()
	screens.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(screens)
	var colours := ["red", "green"]
	var lit := ""
	var ring := ""
	match index:
		0:
			screens.circles = ["", "red"]   # the pause, then the circle
		1:
			screens.circles = ["red"]
			lit = "red"
		2:
			screens.circles = [""]
		_:
			screens.circles = [""]
			screens.chip = "blue"
			colours = ["red", "green", "blue"]
			ring = "blue"
	var row := UI.hbox(12)
	for c in colours:
		var edge := Color(0, 0, 0, 0)
		if c == lit:
			edge = UIStyle.SUCCESS   # the right button, as the game marks it
		elif c == ring:
			edge = UIStyle.ACCENT    # the new colour's ring (mockup 8)
		row.add_child(HowToPictures.colour_key(LABELS[c], Settings.color_for(c), edge))
	col.add_child(row)
	return pic


class Screens extends Control:
	## One dark screen, or two with an arrow between them (first, then). Each holds
	## a circle in a colour ("" = empty), 0.48 of the screen's height across, or
	## the "New colour" chip at its top.
	var circles: Array = [""]
	var chip := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := circles.size()
		var arrow := float(UIStyle.px(36)) if n > 1 else 0.0
		var w := (size.x - arrow * (n - 1)) / n
		for i in n:
			var r := Rect2(i * (w + arrow), 0, w, size.y)
			var sb := UIStyle.box(UIStyle.GROUND, 14, UIStyle.BORDER, 2)
			draw_style_box(sb, r)
			var c := str(circles[i])
			if c != "":
				draw_circle(r.get_center(), minf(r.size.y, r.size.x) * 0.24, Settings.color_for(c), true, -1.0, true)
			if i < n - 1:
				_arrow(Vector2(r.end.x + arrow * 0.25, r.get_center().y), Vector2(r.end.x + arrow * 0.75, r.get_center().y))
		if chip != "":
			_chip(Rect2(0, 0, w, size.y), chip)

	func _arrow(a: Vector2, b: Vector2) -> void:
		var wpx := float(UIStyle.px(2))
		var head := float(UIStyle.px(6))
		draw_line(a, b, UIStyle.MUTED, wpx, true)
		draw_polyline(PackedVector2Array([b + Vector2(-head, -head), b, b + Vector2(-head, head)]), UIStyle.MUTED, wpx, true)

	func _chip(screen: Rect2, c: String) -> void:
		## "New colour: BLUE" as the game shows it (mockup 8), a size smaller.
		var font := UIStyle.bold_font()
		var fs := UIStyle.px(15)
		var text := "New colour: " + str(LABELS.get(c, c.to_upper()))
		var dot := float(UIStyle.px(11))
		var pad := Vector2(UIStyle.px(12), UIStyle.px(7))
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cw := pad.x * 2.0 + dot + UIStyle.px(8) + tw
		var ch := font.get_height(fs) + pad.y * 2.0
		var r := Rect2(screen.position.x + (screen.size.x - cw) / 2.0, screen.position.y + UIStyle.px(12), cw, ch)
		draw_style_box(UIStyle.box(UIStyle.ACCENT_DIM, 999), r)
		draw_circle(Vector2(r.position.x + pad.x + dot / 2.0, r.get_center().y), dot / 2.0, Settings.color_for(c), true, -1.0, true)
		var base := r.position.y + pad.y + font.get_ascent(fs)
		draw_string(font, Vector2(r.position.x + pad.x + dot + UIStyle.px(8), base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.ACCENT)
