extends RefCounted
## Dual Task's how-to-play pictures (round 8, 15 Dec, mockup 7), drawn like the
## game (presentations/stimuli/dual.gd): the letter in the top box, the number in
## the bottom box. Card 1: K and 7. Cards 2 to 4: a line saying what matches, the
## two boxes, and the LETTER and NUMBER buttons with the right ones lit.
## Sizes from the mockup: the boxes are 250 by 220 on card 1 and 220 by 170 on
## the others. With the line over them and the buttons, cards 2 to 4 are 260 tall,
## more than other pictures (220), as mockup 7 draws them.

const Dual := preload("res://presentations/stimuli/dual.gd")
const TALL := 260.0   # cards 2 to 4: 18 (line) + 12 + 170 (boxes) + 12 + 48 (buttons)

const ROWS := [
	{"letter": "K", "digit": "7"},
	{"text": "E is a vowel", "letter": "E", "digit": "3", "lit": ["LETTER"]},
	{"text": "6 is even", "letter": "M", "digit": "6", "lit": ["NUMBER"]},
	{"text": "A is a vowel and 4 is even", "letter": "A", "digit": "4", "lit": ["LETTER", "NUMBER"]},
]


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var row: Dictionary = ROWS[clampi(index, 0, 3)]
	var boxes := Boxes.new()
	boxes.letter = str(row["letter"])
	boxes.digit = str(row["digit"])
	if index <= 0:
		boxes.base = Vector2(250, 220)
		boxes.text_size = 58.0
		boxes.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.add_child(boxes)
		return pic
	pic.custom_minimum_size.y = UIStyle.px(TALL)
	boxes.base = Vector2(220, 170)
	boxes.text_size = 46.0
	boxes.custom_minimum_size.y = UIStyle.px(170)
	var col := HowToPictures.column(pic, 12)
	col.add_child(HowToPictures.match_label(str(row["text"])))
	col.add_child(boxes)
	col.add_child(HowToPictures.keys(["LETTER", "NUMBER"], row["lit"]))
	return pic


class Boxes extends Control:
	## The two boxes as the mockup draws them in base (design px): 7 in from the
	## sides, the top box from 9 to the middle less 4, a 1.6 px line at the middle,
	## the bottom box from the middle plus 3 to 4 from the bottom; letters centred
	## in each half. Scaled down as one piece when the space is smaller.
	var letter := ""
	var digit := ""
	var base := Vector2(220, 170)
	var text_size := 46.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var full := base * UIStyle.SCALE
		var s := minf(1.0, minf(size.x / full.x, size.y / full.y))
		var w := full.x * s
		var h := full.y * s
		var o := Vector2((size.x - w) / 2.0, (size.y - h) / 2.0)
		var u := UIStyle.SCALE * s   # one mockup px here
		var top := Rect2(o + Vector2(7, 9) * u, Vector2(w - 14 * u, h / 2.0 - 13 * u))
		var bottom := Rect2(o + Vector2(7 * u, h / 2.0 + 3 * u), Vector2(w - 14 * u, h / 2.0 - 7 * u))
		_box(top, Dual.PANEL_TOP, 2 * u)
		_box(bottom, Dual.PANEL_BOTTOM, 2 * u)
		draw_line(o + Vector2(7 * u, h / 2.0), o + Vector2(w - 7 * u, h / 2.0), Dual.DIVIDER, 1.6 * u, true)
		var fs := int(round(text_size * u))
		_text(letter, o + Vector2(w / 2.0, h / 4.0), fs)
		_text(digit, o + Vector2(w / 2.0, h * 0.75), fs)

	func _box(r: Rect2, c: Color, radius: float) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(round(radius)))
		sb.anti_aliasing = true
		draw_style_box(sb, r)

	func _text(t: String, center: Vector2, fs: int) -> void:
		# weight 600 in the mockup: Godot's own font is the semi-bold one
		var font := ThemeDB.fallback_font
		var base_y := center.y + fs * 0.36   # capitals and digits centred on the line
		draw_string(font, Vector2(center.x - size.x, base_y), t, HORIZONTAL_ALIGNMENT_CENTER, size.x * 2.0, fs, UIStyle.TEXT)
