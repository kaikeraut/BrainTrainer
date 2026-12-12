extends RefCounted
## generator.type == "mental_rotation". A chiral polyomino of d.cells unit squares
## (stim.left, Array of [x, y]) and a probe (stim.right) that is the same figure or its
## mirror image; the renderer draws the probe rotated by stim.angle degrees (a signed
## multiple of params.angle_step with magnitude in [params.angle_min, d.angle_max]).
## expected: "same" or "mirror".


static func _normalize(cells: Array) -> Array:
	var mx := 1 << 30
	var my := 1 << 30
	for c in cells:
		mx = mini(mx, int(c[0]))
		my = mini(my, int(c[1]))
	var out: Array = []
	for c in cells:
		out.append([int(c[0]) - mx, int(c[1]) - my])
	out.sort_custom(func(p, q): return p[0] < q[0] if p[0] != q[0] else p[1] < q[1])
	return out


static func _rotate90(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		out.append([-int(c[1]), int(c[0])])
	return out


static func _mirror(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		out.append([-int(c[0]), int(c[1])])
	return out


## True when some rotation of the mirror image coincides with the shape (achiral).
static func _is_achiral(cells: Array) -> bool:
	var ref := _normalize(cells)
	var m := _mirror(cells)
	for _r in 4:
		if _normalize(m) == ref:
			return true
		m = _rotate90(m)
	return false


static func _grow(n: int, rng: RandomNumberGenerator) -> Array:
	var cells: Array = [[0, 0]]
	while cells.size() < n:
		var frontier: Array = []
		for c in cells:
			for dxy in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var p := [int(c[0]) + dxy[0], int(c[1]) + dxy[1]]
				if not cells.has(p) and not frontier.has(p):
					frontier.append(p)
		cells.append(frontier[rng.randi_range(0, frontier.size() - 1)])
	return cells


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var n := maxi(4, int(d["cells"]))
	var angle_min := int(params.get("angle_min", 30))
	var angle_step := maxi(1, int(params.get("angle_step", 15)))
	var angle_max := maxi(angle_min, int(d["angle_max"]))
	var window := int(d["response_window_ms"])

	var shape: Array = []
	var ok := false
	for _attempt in 200:
		shape = _grow(n, rng)
		if not _is_achiral(shape):
			ok = true
			break
	if not ok:
		shape = []
		for i in n - 1:
			shape.append([0, i])
		shape.append([1, n - 2])
	shape = _normalize(shape)

	var steps := (angle_max - angle_min) / angle_step
	var angle := angle_min + angle_step * rng.randi_range(0, steps)
	if rng.randf() < 0.5:
		angle = -angle
	var mirrored := rng.randf() < float(params.get("mirror_rate", 0.5))
	var probe := _normalize(_mirror(shape)) if mirrored else shape.duplicate(true)
	return {
		"kind": "shape_pair", "left": shape, "right": probe, "angle": angle,
		"expected": "mirror" if mirrored else "same",
		"is_target": true, "item_count": 1,
		"options": ["same", "mirror"], "exposure_ms": window,
		"prompt": "Same shape, or its mirror image?",
	}
