class_name Breathing
extends RefCounted
## One person's breathing preferences and the clock for a single break.
## These breaks have no TaskSpec, points, difficulty or training session.

const BOX := "Box"
const SIGH := "Sigh"
const DEFAULTS := {"pattern": BOX, "minutes": 1, "box_in": 4, "hold": 4, "box_out": 4, "sigh_in": 3, "sigh_out": 6}

var prefs := DEFAULTS.duplicate()
var steps: Array[int] = []
var cycle := 0
var target := 0
var finish := 0
var elapsed := 0.0
var phase := 0
var fraction := 0.0
var count := 0
var running := false


func _init() -> void:
	var saved := Store.load_json("breathe")
	for key in DEFAULTS:
		if key == "pattern":
			prefs.pattern = SIGH if saved.get(key) == SIGH else BOX
		elif saved.get(key) is float or saved.get(key) is int:
			prefs[key] = bounded(key, int(saved[key]))


static func bounded(key: String, value: int) -> int:
	return clampi(value, 0 if key == "hold" else 1, 15 if key == "minutes" else 10)


func change(key: String, value: Variant) -> void:
	if running or not DEFAULTS.has(key):
		return
	if key == "pattern":
		prefs.pattern = SIGH if value == SIGH else BOX
	else:
		prefs[key] = bounded(key, int(value))
	Store.save_json("breathe", prefs)


func start() -> void:
	if prefs.pattern == BOX:
		steps = [prefs.box_in, prefs.hold, prefs.box_out, prefs.hold]
	else:
		steps = [prefs.sigh_in, 1, prefs.sigh_out]
	cycle = 0
	for seconds in steps:
		cycle += seconds
	target = prefs.minutes * 60
	finish = ceili(float(target) / cycle) * cycle
	running = true
	elapsed = 0.0
	advance(0.0)


func advance(delta: float) -> void:
	# Solve from elapsed time so a skipped frame or a zero hold cannot stall the cue.
	if not running:
		return
	elapsed = minf(elapsed + maxf(0.0, delta), finish)
	if elapsed >= finish:
		stop()
		return
	var offset := fmod(elapsed, cycle)
	phase = 0
	while offset >= steps[phase]:
		offset -= steps[phase]
		phase += 1
	fraction = offset / steps[phase]
	count = ceili(steps[phase] - offset)


func stop() -> void:
	if not running:
		return
	running = false
	if elapsed >= 1.0:
		Store.append("breathing_breaks", {
			"ts": Store.now(), "day": Time.get_date_string_from_system(),
			"pattern": prefs.pattern, "seconds": int(elapsed), "target_s": target,
			"steps": steps, "completed": elapsed >= finish,
		})


static func this_week(today := Time.get_date_string_from_system()) -> Array:
	# Use the local day recorded at completion, even after a change of time zone.
	var day := Time.get_unix_time_from_datetime_string(today)
	var weekday := int(Time.get_date_dict_from_unix_time(day).weekday)
	var monday := Time.get_date_string_from_unix_time(day - (weekday + 6) % 7 * 86400)
	var rows := Store.read_all("breathing_breaks").filter(func(row):
		var date := str(row.get("day", ""))
		return date >= monday and date <= today)
	rows.reverse()
	return rows


static func total(rows: Array) -> int:
	var seconds := 0
	for row in rows:
		seconds += int(row.seconds)
	return seconds


static func duration(seconds: int) -> String:
	if seconds == 0:
		return "0 min"
	if seconds < 60:
		return "%d sec" % seconds
	return "%d min" % (seconds / 60) + (" %d s" % (seconds % 60) if seconds % 60 else "")
