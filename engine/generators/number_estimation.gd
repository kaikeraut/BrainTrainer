extends RefCounted

const LEVELS := [[5,10,3000,0.30], [10,20,3000,0.24], [15,30,2500,0.20], [20,40,2500,0.17],
	[30,60,2000,0.14], [40,80,2000,0.11], [50,100,1500,0.085], [75,150,1500,0.06]]

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var level: Array = LEVELS[int(d.stage) - 1]
	var count := rng.randi_range(level[0], level[1])
	var gap := maxi(1, roundi(count * level[3]))
	var slot := rng.randi_range(0, mini(3, floori(float(count - 1) / gap)))
	var options := []
	for i in 4:
		options.append(count + (i - slot) * gap)
	return {"kind":"estimate", "prompt":"How many dots?", "label":"Answer", "expected":count,
		"options":VisualMemoryShown._shuffle(options, rng), "item_count":1, "timeout_ms":10000,
		"exposure_ms":level[2], "dots":scatter(count, rng)}


static func scatter(count: int, rng: RandomNumberGenerator) -> Array:
	var dots := []
	for attempt in 12000:
		var point := Vector2(rng.randf_range(16,584), rng.randf_range(16,484))
		if dots.all(func(other): return point.distance_squared_to(other) >= 900):
			dots.append(point)
			if dots.size() == count:
				return dots
	# Bounded fallback with room for every dot and a clear gap between neighbours.
	var cells := VisualMemoryShown._shuffle(range(300), rng)
	dots.clear()
	for cell in cells.slice(0, count):
		dots.append(Vector2(15 + int(cell)%20 * 30, 16 + floori(float(cell)/20) * 33))
	return dots
