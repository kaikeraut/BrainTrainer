class_name UICharts
extends RefCounted
## Charts drawn in code for Reports (round 7, 14 Dec, mockups 3 and 4): minutes
## as day or week bars, assessments against your starting point, and difficulty
## reached after each game. Sizes in mockup pixels through UIStyle.px().


static func _font(bold: bool) -> Font:
	return UIStyle.bold_font() if bold else UIStyle.regular_font()


static func text_at(c: CanvasItem, pos: Vector2, text: String, size: float, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, bold: bool = false) -> void:
	## Draws text with its baseline at pos.y; pos.x is the left, centre or right edge.
	var f := _font(bold)
	var fs := UIStyle.px(size)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	c.draw_string(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


static func text_width(text: String, size: float, bold: bool = false) -> float:
	return _font(bold).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(size)).x


static func dashed_circle(c: CanvasItem, center: Vector2, r: float, color: Color, width: float) -> void:
	var n := 12
	for i in n:
		if i % 2 == 0:
			c.draw_arc(center, r, TAU * i / n, TAU * (i + 1) / n, 4, color, width, true)


## Minutes by day or week (mockup 3). bars: [{value, top, bottom, today}].
class DayBars extends Control:
	var bars: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(190))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if bars.is_empty():
			return
		var w := size.x
		var label_h := float(UIStyle.px(34))
		var top_pad := float(UIStyle.px(22))
		var base := size.y - label_h
		var plot_h := base - top_pad
		var vmax := 1.0
		for e in bars:
			vmax = maxf(vmax, float(e["value"]))
		var n := bars.size()
		var slot := w / maxf(n, 1)
		var bw := minf(slot * 0.62, float(UIStyle.px(30)))
		if n <= 2:
			slot = minf(slot, float(UIStyle.px(70)))
			bw = minf(bw, float(UIStyle.px(40)))
		draw_line(Vector2(0, base), Vector2(w, base), UIStyle.BORDER, 2.0)
		for i in n:
			var e: Dictionary = bars[i]
			var cx := slot * (i + 0.5)
			var v := float(e["value"])
			var today := bool(e.get("today", false))
			if v <= 0.0:
				draw_rect(Rect2(cx - bw / 2.0, base - 3.0, bw, 3.0), UIStyle.SURFACE_HI)
				UICharts.text_at(self, Vector2(cx, base - UIStyle.px(8)), "0", 11, UIStyle.FAINT)
			else:
				var h := maxf(plot_h * v / vmax, 4.0)
				var sb := StyleBoxFlat.new()
				sb.bg_color = UIStyle.ACCENT if today else Color("#2E7D72")
				sb.corner_radius_top_left = UIStyle.px(5)
				sb.corner_radius_top_right = UIStyle.px(5)
				sb.anti_aliasing = true
				draw_style_box(sb, Rect2(cx - bw / 2.0, base - h, bw, h))
				UICharts.text_at(self, Vector2(cx, base - h - UIStyle.px(6)), str(int(round(v))), 13, UIStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
			var col := UIStyle.TEXT if today else UIStyle.MUTED
			UICharts.text_at(self, Vector2(cx, base + UIStyle.px(14)), str(e["top"]), 11, col, HORIZONTAL_ALIGNMENT_CENTER, today)
			if str(e.get("bottom", "")) != "":
				UICharts.text_at(self, Vector2(cx, base + UIStyle.px(28)), str(e["bottom"]), 11, col, HORIZONTAL_ALIGNMENT_CENTER, today)


## Home's This week (round 10, 16 Dec, style A): one bar per day, Monday to Sunday,
## as high as the day's score out of 1000, with the score above it. Today's bar is
## bright and its letter bold; a day without plays is a thin line, darker for the
## days still to come. days: [{score, today, future}] from ScoreHistory.week.
class WeekBars extends Control:
	const LETTERS := ["M", "T", "W", "T", "F", "S", "S"]
	var days: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(124))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := days.size()
		if n == 0:
			return
		var base := size.y - float(UIStyle.px(22))
		var plot_h := base - float(UIStyle.px(18))
		var gap := float(UIStyle.px(7))
		var bw := (size.x - gap * (n - 1)) / n
		for i in n:
			var e: Dictionary = days[i]
			var x := i * (bw + gap)
			var cx := x + bw / 2.0
			var today := bool(e.get("today", false))
			var v := float(e.get("score", -1.0))
			if v < 0.0:
				var line_c := UIStyle.SURFACE_HI if bool(e.get("future", false)) else UIStyle.BORDER
				draw_style_box(UIStyle.box(line_c, 1.5), Rect2(x, base - UIStyle.px(3), bw, UIStyle.px(3)))
			else:
				var h := maxf(plot_h * clampf(v / float(PlayScore.MAX_SCORE), 0.0, 1.0), float(UIStyle.px(4)))
				var sb := StyleBoxFlat.new()
				sb.bg_color = UIStyle.ACCENT if today else UIStyle.ACCENT_MID
				sb.corner_radius_top_left = UIStyle.px(4)
				sb.corner_radius_top_right = UIStyle.px(4)
				sb.anti_aliasing = true
				draw_style_box(sb, Rect2(x, base - h, bw, h))
				UICharts.text_at(self, Vector2(cx, base - h - UIStyle.px(5)), str(int(round(v))), 11, UIStyle.ACCENT if today else UIStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER, today)
			UICharts.text_at(self, Vector2(cx, base + UIStyle.px(16)), str(LETTERS[i % 7]), 11, UIStyle.TEXT if today else UIStyle.FAINT, HORIZONTAL_ALIGNMENT_CENTER, today)


## How you felt (16 Dec, sketch A): one check-in answer over the last 7 days.
## levels: its 3 answers, best first ("Sharp", "OK", "Tired"); days: [{top,
## bottom, today, values}] where values holds 1 to 3 for each session that day,
## in order. Dots side by side when a day has more than one; the line joins
## them and breaks over a day with no session. axis_w: the left labels' width,
## the same for both charts so their days line up.
class FeltChart extends Control:
	var levels: Array = []
	var days: Array = []
	var color := UIStyle.ACCENT
	var axis_w := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(130))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if levels.size() != 3 or days.is_empty():
			return
		var label_w := axis_w if axis_w > 0.0 else float(UIStyle.px(56))
		var top := float(UIStyle.px(10))
		var bottom := size.y - float(UIStyle.px(44))
		var left := label_w
		var right := size.x
		var ys: Array = []
		for k in 3:
			var y := top + (bottom - top) * k / 2.0
			ys.append(y)
			draw_line(Vector2(left, y), Vector2(right, y), Color(UIStyle.BORDER, 0.55), 1.0)
			UICharts.text_at(self, Vector2(label_w - UIStyle.px(10), y + UIStyle.px(4)), str(levels[k]), 11, UIStyle.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		var n := days.size()
		var slot := (right - left) / n
		var pts: Array = []   # Vector2 for a dot; null for a day with none, which breaks the line
		for i in n:
			var e: Dictionary = days[i]
			var cx := left + slot * (i + 0.5)
			var vals: Array = e.get("values", [])
			var k := vals.size()
			if k == 0:
				pts.append(null)
			var step := minf(float(UIStyle.px(13)), slot * 0.8 / maxf(k, 1))
			for j in k:
				pts.append(Vector2(cx + (j - (k - 1) * 0.5) * step, ys[3 - clampi(int(vals[j]), 1, 3)]))
			var today := bool(e.get("today", false))
			var col := UIStyle.TEXT if today else UIStyle.MUTED
			UICharts.text_at(self, Vector2(cx, size.y - UIStyle.px(20)), str(e.get("top", "")), 11, col, HORIZONTAL_ALIGNMENT_CENTER, today)
			UICharts.text_at(self, Vector2(cx, size.y - UIStyle.px(6)), str(e.get("bottom", "")), 11, col, HORIZONTAL_ALIGNMENT_CENTER, today)
		for i in range(1, pts.size()):
			if pts[i - 1] != null and pts[i] != null:
				draw_line(pts[i - 1], pts[i], color, 2.0, true)
		for p in pts:
			if p != null:
				draw_circle(p, UIStyle.px(6.5), UIStyle.SURFACE, true, -1.0, true)   # a ring in the card's colour keeps touching dots apart
				draw_circle(p, UIStyle.px(4.5), color, true, -1.0, true)


## Assessments against the starting point (mockup 4). Values are in the game's
## unit; for times `invert` puts faster at the top. points: [{v, x_label, label}]
## (the first is the start); old: {v, label} greyed; next_label: an empty circle.
class AssessChart extends Control:
	var points: Array = []
	var start_label := ""
	var old: Dictionary = {}
	var next_label := ""
	var next_caption := "next"
	var ticks: Array = []        # [{v, label}]
	var axis_title := ""
	var invert := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(150))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _y(v: float, top: float, bottom: float) -> float:
		var lo := float(ticks[0]["v"])
		var hi := float(ticks[-1]["v"])
		var f := (v - lo) / maxf(hi - lo, 1e-6)
		if invert:
			f = 1.0 - f
		return bottom - (bottom - top) * f

	func _draw() -> void:
		if ticks.size() < 2:
			return
		var axis_w := float(UIStyle.px(34))
		var top := float(UIStyle.px(20))
		var bottom := size.y - float(UIStyle.px(26))
		var left := axis_w
		var right := size.x - float(UIStyle.px(4))
		for t in ticks:
			var y := _y(float(t["v"]), top, bottom)
			draw_line(Vector2(left, y), Vector2(right, y), Color(UIStyle.BORDER, 0.55), 1.0)
			UICharts.text_at(self, Vector2(axis_w - UIStyle.px(8), y + UIStyle.px(4)), str(t["label"]), 11, UIStyle.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		if axis_title != "":
			UICharts.text_at(self, Vector2(left + UIStyle.px(2), top - UIStyle.px(8)), axis_title, 11, UIStyle.FAINT, HORIZONTAL_ALIGNMENT_LEFT)
		var slots := points.size() + (1 if not old.is_empty() else 0) + (1 if next_label != "" else 0)
		slots = maxi(slots, 2)
		var step := (right - left) / slots
		var xs: Array = []
		var i0 := 1 if not old.is_empty() else 0
		for i in points.size():
			xs.append(left + step * (i + i0 + 0.5))
		var x_next := left + step * (points.size() + i0 + 0.5)
		# old start: grey dashed line up to the new start, its dot and label
		if not old.is_empty():
			var oy := _y(float(old["v"]), top, bottom)
			var ox := left + step * 0.5
			var end_x: float = xs[0] if not xs.is_empty() else (x_next if next_label != "" else right)
			draw_dashed_line(Vector2(ox, oy), Vector2(end_x, oy), UIStyle.FAINT, 2.0, float(UIStyle.px(6)))
			draw_circle(Vector2(ox, oy), UIStyle.px(5), UIStyle.FAINT, true, -1.0, true)
			UICharts.text_at(self, Vector2(ox, oy + UIStyle.px(16)), str(old["label"]), 12, UIStyle.FAINT, HORIZONTAL_ALIGNMENT_LEFT)
			UICharts.text_at(self, Vector2(ox, size.y - UIStyle.px(6)), str(old.get("x_label", "")), 12, UIStyle.MUTED)
		if points.is_empty():
			if next_label != "":
				var sy := _y(float(old.get("v", ticks[0]["v"])), top, bottom)
				UICharts.dashed_circle(self, Vector2(x_next, sy), UIStyle.px(6), UIStyle.MUTED, 2.0)
				UICharts.text_at(self, Vector2(x_next, sy - UIStyle.px(12)), next_caption, 12, UIStyle.MUTED)
				UICharts.text_at(self, Vector2(x_next, size.y - UIStyle.px(6)), next_label, 12, UIStyle.MUTED)
			return
		# start line from the first point to the right edge
		var s0: Dictionary = points[0]
		var sy0 := _y(float(s0["v"]), top, bottom)
		draw_line(Vector2(xs[0], sy0), Vector2(right, sy0), UIStyle.ACCENT, 2.5, true)
		var label_below := true
		for i in range(1, points.size()):
			if _y(float(points[i]["v"]), top, bottom) > sy0:
				label_below = false
		var ly := sy0 + (UIStyle.px(24) if label_below else -UIStyle.px(14))   # clear of the "next" circle
		UICharts.text_at(self, Vector2(right, ly), start_label, 12, UIStyle.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
		# later assessments
		for i in range(1, points.size()):
			var a := Vector2(xs[i - 1], _y(float(points[i - 1]["v"]), top, bottom))
			var z := Vector2(xs[i], _y(float(points[i]["v"]), top, bottom))
			draw_line(a, z, UIStyle.MUTED, 2.0, true)
		for i in points.size():
			var p := Vector2(xs[i], _y(float(points[i]["v"]), top, bottom))
			draw_circle(p, UIStyle.px(5.5), UIStyle.ACCENT, true, -1.0, true)
			if i > 0 and str(points[i].get("label", "")) != "":
				UICharts.text_at(self, Vector2(p.x, p.y - UIStyle.px(10)), str(points[i]["label"]), 13, UIStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
			UICharts.text_at(self, Vector2(p.x, size.y - UIStyle.px(6)), str(points[i]["x_label"]), 12, UIStyle.MUTED)
		if next_label != "":
			UICharts.dashed_circle(self, Vector2(x_next, sy0), UIStyle.px(6), UIStyle.MUTED, 2.0)
			UICharts.text_at(self, Vector2(x_next, sy0 - UIStyle.px(12)), next_caption, 12, UIStyle.MUTED)
			UICharts.text_at(self, Vector2(x_next, size.y - UIStyle.px(6)), next_label, 12, UIStyle.MUTED)


## Difficulty reached after each game, 0 to 100 % (mockup 4). points: [{reach, label}].
class ReachChart extends Control:
	var points: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(118))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var axis_w := float(UIStyle.px(40))
		var top := float(UIStyle.px(16))
		var bottom := size.y - float(UIStyle.px(24))
		var left := axis_w
		var right := size.x - float(UIStyle.px(8))
		for g in [[1.0, "100%"], [0.5, "50%"], [0.0, "0%"]]:
			var y := bottom - (bottom - top) * float(g[0])
			draw_line(Vector2(left, y), Vector2(right, y), Color(UIStyle.BORDER, 0.55), 1.0)
			UICharts.text_at(self, Vector2(axis_w - UIStyle.px(8), y + UIStyle.px(4)), str(g[1]), 11, UIStyle.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		var n := points.size()
		if n == 0:
			return
		var slots := maxi(n, 2)
		var step := (right - left) / slots
		var pts: Array = []
		for i in n:
			pts.append(Vector2(left + step * (i + 0.5), bottom - (bottom - top) * clampf(float(points[i]["reach"]), 0.0, 1.0)))
		for i in range(1, n):
			draw_line(pts[i - 1], pts[i], UIStyle.MUTED, 2.0, true)
		var r := UIStyle.px(5.0 if n <= 12 else 3.5)
		for i in n:
			draw_circle(pts[i], r, UIStyle.ACCENT, true, -1.0, true)
		for i in ([0] if n == 1 else [0, n - 1]):
			var p: Vector2 = pts[i]
			UICharts.text_at(self, Vector2(p.x, p.y - UIStyle.px(10)), "%d%%" % int(round(float(points[i]["reach"]) * 100.0)), 13, UIStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
			var align := HORIZONTAL_ALIGNMENT_CENTER
			var lx := p.x
			var lw := UICharts.text_width(str(points[i]["label"]), 12)
			if lx - lw / 2.0 < 0.0:
				lx = 0.0
				align = HORIZONTAL_ALIGNMENT_LEFT
			elif lx + lw / 2.0 > size.x:
				lx = size.x
				align = HORIZONTAL_ALIGNMENT_RIGHT
			UICharts.text_at(self, Vector2(lx, size.y - UIStyle.px(6)), str(points[i]["label"]), 12, UIStyle.MUTED, align)


class TrendChart extends Control:
	## Round 9 (16 Dec, mockup): a game's score or difficulty reached over days, weeks or
	## months. points [{v, label}] oldest first, each the average of that period's plays;
	## ticks [{v, label}] lowest first (the grid lines); ref_v >= 0 draws the dashed line
	## of the first test's score, with ref_label at its right end. Dates under the first,
	## middle and last dots.
	var points: Array = []
	var ticks: Array = []
	var ref_v := -1.0
	var ref_label := ""

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(130))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if ticks.size() < 2:
			return
		var axis_w := float(UIStyle.px(40))
		var top := float(UIStyle.px(10))
		var bottom := size.y - float(UIStyle.px(24))
		var left := axis_w
		var right := size.x - float(UIStyle.px(10))
		var lo := float(ticks[0]["v"])
		var hi := float(ticks[-1]["v"])
		var y_of := func(v: float) -> float: return bottom - (bottom - top) * clampf((v - lo) / maxf(hi - lo, 1e-6), 0.0, 1.0)
		for t in ticks:
			var y: float = y_of.call(float(t["v"]))
			draw_line(Vector2(left, y), Vector2(right, y), Color(UIStyle.BORDER, 0.55), 1.0)
			UICharts.text_at(self, Vector2(axis_w - UIStyle.px(6), y + UIStyle.px(4)), str(t["label"]), 11, UIStyle.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		if ref_v >= 0.0:
			var ry: float = y_of.call(ref_v)
			draw_dashed_line(Vector2(left, ry), Vector2(right, ry), UIStyle.MUTED, 1.5, float(UIStyle.px(6)), true, true)
			var below := ry + UIStyle.px(15) <= bottom - UIStyle.px(2)
			UICharts.text_at(self, Vector2(right, ry + UIStyle.px(15) if below else ry - UIStyle.px(5)), ref_label, 11, UIStyle.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		var n := points.size()
		if n == 0:
			return
		var pts: Array = []
		for i in n:
			var x := (left + right) / 2.0 if n == 1 else left + (right - left) * float(i) / float(n - 1)
			pts.append(Vector2(x, y_of.call(float(points[i]["v"]))))
		if n >= 2:
			draw_polyline(PackedVector2Array(pts), UIStyle.ACCENT, 2.0, true)
		for p in pts:
			draw_circle(p, UIStyle.px(5.0), UIStyle.SURFACE, true, -1.0, true)
			draw_circle(p, UIStyle.px(3.5), UIStyle.ACCENT, true, -1.0, true)
		var shown: Array = range(n) if n <= 4 else [0, n / 2, n - 1]   # dates: all of up to 4, else first, middle, last
		for i in shown:
			var align := HORIZONTAL_ALIGNMENT_CENTER
			if n > 1 and i == 0:
				align = HORIZONTAL_ALIGNMENT_LEFT
			elif n > 1 and i == n - 1:
				align = HORIZONTAL_ALIGNMENT_RIGHT
			var lx: float = pts[i].x
			if align == HORIZONTAL_ALIGNMENT_LEFT:
				lx = maxf(0.0, lx - UIStyle.px(4))
			elif align == HORIZONTAL_ALIGNMENT_RIGHT:
				lx = minf(size.x, lx + UIStyle.px(4))
			UICharts.text_at(self, Vector2(lx, size.y - UIStyle.px(6)), str(points[i]["label"]), 11, UIStyle.FAINT, align)


# ---- the difficulty card (round 7, mockup 7) ----

static func seg(c: CanvasItem, x0: float, x1: float, full_w: float, h: float, color: Color) -> void:
	## One piece of a thin bar; the ends of the bar are rounded, the joins are not.
	if x1 - x0 < 0.5:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.anti_aliasing = true
	var r := int(h / 2.0)
	if x0 <= 0.5:
		sb.corner_radius_top_left = r
		sb.corner_radius_bottom_left = r
	if x1 >= full_w - 0.5:
		sb.corner_radius_top_right = r
		sb.corner_radius_bottom_right = r
	c.draw_style_box(sb, Rect2(x0, 0.0, x1 - x0, h))


static func hatch(c: CanvasItem, rect: Rect2, color: Color) -> void:
	## Diagonal stripes, 3 px wide every 6 px (mockup 7): the difficulty given back.
	if rect.size.x < 0.5 or rect.size.y < 0.5:
		return
	var h := rect.size.y
	var period := float(UIStyle.px(6)) * 1.4142
	var width := float(UIStyle.px(3)) * 1.4142
	var box := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var x := rect.position.x - h - width
	while x < rect.end.x:
		var y0 := rect.position.y
		var stripe := PackedVector2Array([Vector2(x, y0), Vector2(x + width, y0), Vector2(x + width + h, y0 + h), Vector2(x + h, y0 + h)])
		for poly in Geometry2D.intersect_polygons(stripe, box):
			if poly.size() >= 3:
				c.draw_colored_polygon(poly, color)
		x += period


static func legend_item(color: Color, hatched: bool, text: String) -> HBoxContainer:
	## A colour key and its words: "Start 14%", "Now 43%".
	var row := UI.hbox(6)
	row.add_child(Swatch.new(color, hatched))
	row.add_child(UI.label(text, "Small"))
	return row


## The bar under "Difficulty up: 14% → 43%" (mockup 7): the start in dim teal, the
## gain in teal; going down, the part given back is striped amber.
class ChangeBar extends Control:
	var a := 0.0
	var b := 0.0
	var dir := "steady"

	func _init(p_a: float = 0.0, p_b: float = 0.0, p_dir: String = "steady") -> void:
		a = clampf(p_a, 0.0, 1.0)
		b = clampf(p_b, 0.0, 1.0)
		dir = p_dir
		custom_minimum_size = Vector2(0, UIStyle.px(8))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		UICharts.seg(self, 0.0, w, w, h, UIStyle.SURFACE_HI)
		match dir:
			"up":
				UICharts.seg(self, 0.0, w * a, w, h, UIStyle.ACCENT_MID)
				UICharts.seg(self, w * a, w * b, w, h, UIStyle.ACCENT)
			"down":
				UICharts.seg(self, 0.0, w * b, w, h, UIStyle.ACCENT_MID)
				UICharts.hatch(self, Rect2(w * b, 0.0, w * (a - b), h), UIStyle.PROGRESS)
			_:
				UICharts.seg(self, 0.0, w * b, w, h, UIStyle.ACCENT_MID)


class Swatch extends Control:
	var color := Color.WHITE
	var hatched := false

	func _init(c: Color = Color.WHITE, p_hatched: bool = false) -> void:
		color = c
		hatched = p_hatched
		custom_minimum_size = Vector2(UIStyle.px(12), UIStyle.px(8))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if hatched:
			UICharts.hatch(self, Rect2(Vector2.ZERO, size), color)
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(UIStyle.px(2))
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
