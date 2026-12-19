extends Control
## The same landscape in the header and behind the breath guide. Only the light
## changes during a break. Cache each redraw until the next visible change.

var header := false
var light := 0.0
const NIGHT := ["0a1126", "19385a", "3b7391", "213956"]
const DAWN := ["152b50", "465278", "90637d", "ffac77", "ffd597", "764f72"]


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func set_light(amount: float) -> void:
	var next := snappedf(clampf(amount, 0.0, 1.0), 0.002)
	if next != light:
		light = next
		queue_redraw()


func _band(y1: float, y2: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(390, y1), Vector2(390, y2), Vector2(0, y2)]), PackedColorArray([a, a, b, b]))


func _gradient(stops: Array, colors: Array, opacity: float) -> void:
	for i in stops.size() - 1:
		_band(stops[i] * 715, stops[i + 1] * 715, Color(Color(colors[i]), opacity), Color(Color(colors[i + 1]), opacity))


func _ridge(points: Array, color: Color) -> void:
	var path := PackedVector2Array()
	for p in points:
		path.append(Vector2(p[0], p[1]))
	draw_colored_polygon(path, color)


func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var scale_xy := size / Vector2(390, 715)
	draw_set_transform(Vector2.ZERO, 0, scale_xy)
	_gradient([0, 0.62, 0.83, 1], NIGHT, 1.0)
	_gradient([0, 0.42, 0.65, 0.79, 0.86, 1], DAWN, light)
	var rng := RandomNumberGenerator.new()
	rng.seed = 178
	var sun := Vector2(298 if header else 195, 655 - 113 * light)
	var moon := Vector2(310, 214) if header else Vector2(308, 82)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_xy.x)
	var aspect := scale_xy.y / scale_xy.x
	for i in 135:
		var point := Vector2(390 * rng.randf(), 544 * rng.randf() * aspect)
		draw_circle(point, 0.55 + rng.randf() * 0.68, Color(Color("#daedff"), (0.12 + 0.45 * rng.randf()) * (1.0 - light)))
	# Crescent between two circular arcs.
	var crescent := PackedVector2Array()
	for i in 41:
		var angle := lerpf(-PI / 2, PI / 6 - TAU, i / 40.0)
		crescent.append(Vector2.from_angle(angle) * 16)
	for i in range(1, 30):
		var t := i / 30.0
		crescent.append(Vector2(13.856, 8).bezier_interpolate(Vector2(2, 8), Vector2(-5, -4), Vector2(0, -16), t))
	draw_set_transform(moon * scale_xy, 0, Vector2.ONE * scale_xy.x)
	draw_colored_polygon(crescent, Color(Color("#ffe9bc"), 1.0 - light))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_xy.x)
	var center := Vector2(sun.x, sun.y * aspect)
	var sun_alpha := 0.0 if header else light
	for i in range(18, 0, -1):
		draw_circle(center, 23 + i * 6, Color(Color("#ffbe72"), sun_alpha * 0.08 * (1.0 - i / 19.0)))
	draw_circle(center, 23, Color(Color("#fff1be"), sun_alpha), true, -1, true)
	draw_set_transform(Vector2.ZERO, 0, scale_xy)
	_ridge([[0,550],[36,531],[80,563],[121,546],[183,592],[238,567],[270,581],[344,526],[390,551],[390,640],[0,640]], Color("#35476a"))
	_ridge([[0,545],[56,570],[91,568],[157,605],[199,613],[264,585],[294,589],[357,554],[390,560],[390,641],[0,641]], Color("#273a59"))
	_ridge([[0,574],[77,590],[116,608],[211,625],[302,602],[337,584],[390,571],[390,641],[0,641]], Color("#192e49"))
	_band(626, 715, Color("#5f93a5"), Color("#0b1930"))
	for i in 23:
		var from := Vector2(sun.x - rng.randf() * 25 - 4, 627 + i * 3)
		draw_line(from, from + Vector2(rng.randf() * 41 + 7, 0), Color(Color("#ffdd9a"), sun_alpha * (1 - i / 25.0)), 1 + rng.randf(), true)
	_ridge([[0,598],[155,636],[0,649]], Color("#13253b"))
	_ridge([[390,597],[245,642],[390,656]], Color("#13253b"))
	var pine := PackedVector2Array([Vector2(0,-73),Vector2(-8,-48),Vector2(-4,-50),Vector2(-11,-33),Vector2(-6,-36),Vector2(-15,-16),Vector2(-9,-20),Vector2(-18,0),Vector2(18,0),Vector2(9,-20),Vector2(15,-16),Vector2(6,-36),Vector2(11,-33),Vector2(4,-50),Vector2(8,-48)])
	for i in 66:
		var x := rng.randf() * 118
		var h := (1 - x / 155) * (0.4 + rng.randf() * 0.9)
		draw_set_transform(Vector2(x if i % 2 else 390 - x, 631 + x * 0.32) * scale_xy, 0, scale_xy * h)
		draw_colored_polygon(pine, Color("#0d1b30"))
	draw_set_transform(Vector2.ZERO, 0, scale_xy)
	_ridge([[0,627],[163,675],[0,715]], Color("#0d1b30"))
	_ridge([[390,624],[235,681],[390,715]], Color("#0d1b30"))
	if header:
		_band(550, 715, Color(UIStyle.GROUND, 0), UIStyle.GROUND)
