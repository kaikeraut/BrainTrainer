extends Control
## Draw in the mockup's 340-unit square, fitted to the available height and width.

const WARM := Color("#ffd38a")
const LIGHT := Color("#fff3cb")
const CORNERS := [Vector2(72,268), Vector2(72,72), Vector2(268,72), Vector2(268,268)]
const LABELS := ["Inhale", "Hold", "Exhale", "Hold"]
const CENTERS := [Vector2(37,170), Vector2(170,37), Vector2(303,170), Vector2(170,303)]
const ROTATIONS := [-PI / 2, 0.0, PI / 2, 0.0]

var breath: Breathing
var glow := GradientTexture2D.new()


func _init(model: Breathing) -> void:
	breath = model
	# Reuse one radial falloff for the moving point, lit dots and soft Sigh circle.
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.width = 256
	glow.height = 256
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0)])
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not breath.running:
		return
	var scale_by := minf(size.x, size.y) / 340.0
	var origin := (size - Vector2.ONE * 340 * scale_by) / 2
	draw_set_transform(origin, 0, Vector2.ONE * scale_by)
	if breath.prefs.pattern == Breathing.BOX:
		_box()
		for j in 4:
			if breath.steps[j] > 0:
				var active := j == breath.phase
				_text(LABELS[j], origin + CENTERS[j] * scale_by, ROTATIONS[j], roundi(16 * scale_by), active, Color("#ffe1a5") if active else Color("#bbcbe2"))
	else:
		_sigh()
	_text(str(breath.count), size / 2, 0, roundi(56 * scale_by), false, Color.WHITE)


func _text(text: String, center: Vector2, angle: float, px: int, bold: bool, color: Color) -> void:
	draw_set_transform(center, angle)
	var font := UIStyle.bold_font() if bold else UIStyle.regular_font()
	var y := (font.get_ascent(px) - font.get_descent(px)) / 2
	draw_string(font, Vector2(-size.x / 2, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)


func _glow(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(glow, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)


func _box() -> void:
	var current := breath.phase
	var p := breath.fraction
	var previous := (current + 3) % 4
	while breath.steps[previous] == 0:
		previous = (previous + 3) % 4
	draw_rect(Rect2(72, 72, 196, 196), Color("#0b183444"))
	for j in 4:
		var a: Vector2 = CORNERS[j]
		var b: Vector2 = CORNERS[(j + 1) % 4]
		var n := breath.steps[j]
		draw_line(a, b, Color("#a2d4dd80") if n else Color("#a2d4dd38"), 1.6, true)
		if j == current:
			draw_line(a, a.lerp(b, p), WARM, 2.4, true)
		for k in n:
			var u := (k + 0.5) / n
			var dot := a.lerp(b, u)
			var lit := 0.0
			if j == current:
				lit = clampf((p - u) * n * 6 + 0.5, 0, 1)
			elif j == previous and (current != 0 or breath.elapsed >= breath.cycle):
				lit = clampf((u - p) * n * 2 + 0.5, 0, 1)
			draw_circle(dot, 4.6, Color("#7295b0"), true, -1, true)
			if lit > 0:
				_glow(dot, 14, Color(WARM, lit))
				draw_circle(dot, 5.4, Color(WARM, lit), true, -1, true)
	var start: Vector2 = CORNERS[current]
	var light := start.lerp(CORNERS[(current + 1) % 4], p)
	_glow(light, 29, WARM)
	draw_circle(light, 7, LIGHT, true, -1, true)


func _sigh() -> void:
	var eased := (1 - cos(PI * breath.fraction)) / 2
	var fullness := [0.8 * eased, 0.8 + 0.2 * eased, 1.0 - eased]
	var f: float = fullness[breath.phase]
	var radius := 50 + 65 * f
	var color := UIStyle.ACCENT.lerp(Color("#ffc476"), f)
	var center := Vector2(170, 170)
	_glow(center, radius + 42, Color(color, 0.75))
	draw_circle(center, radius, Color(color, 0.55), true, -1, true)
	_glow(center, radius * 1.12, Color("#10243ded"))
	draw_arc(center, radius, 0, TAU, 128, color, 1.8, true)
	draw_arc(center, 138, 0, TAU, 128, Color("#d6eeff68"), 1.5, true)
	var dot := center + Vector2.from_angle(TAU * fmod(breath.elapsed, breath.cycle) / breath.cycle - PI / 2) * 138
	_glow(dot, 20, LIGHT)
	draw_circle(dot, 6, LIGHT, true, -1, true)
