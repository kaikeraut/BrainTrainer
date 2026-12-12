extends Node
## Accessibility and comfort settings (F11.4, F12). Stored next to the data,
## never in trial rows. Applied at startup and whenever changed.
##   font_scale      0.85 .. 1.4   root content scale (all text and controls)
##   colorblind      bool          Okabe-Ito palette for every colour-coded stimulus
##   reduced_motion  bool          presentations skip flashes and animated feedback
##   handedness      "right"|"left" option rows mirrored for left-handed play
##   sound           bool          feedback sounds (no audio assets yet; flag only)

const FILE := "settings"
const DEFAULTS := {"font_scale": 1.0, "colorblind": false, "reduced_motion": false, "handedness": "right", "sound": true}
const STANDARD := {"red": Color(0.93, 0.25, 0.25), "green": Color(0.25, 0.8, 0.35), "blue": Color(0.3, 0.5, 0.98), "yellow": Color(0.98, 0.85, 0.2), "grey": Color(0.55, 0.55, 0.58)}
const OKABE_ITO := {"red": Color("#D55E00"), "green": Color("#009E73"), "blue": Color("#0072B2"), "yellow": Color("#F0E442"), "grey": Color("#999999")}

var values: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	load_state()
	apply()


func load_state() -> void:
	var d := Store.load_json(FILE)
	for k in DEFAULTS:
		values[k] = d.get(k, DEFAULTS[k])


func save_state() -> void:
	Store.save_json(FILE, values)


func set_value(k: String, v) -> void:
	values[k] = v
	save_state()
	apply()


func get_value(k: String):
	return values.get(k, DEFAULTS.get(k))


func apply() -> void:
	var root := get_tree().root
	root.content_scale_factor = clampf(float(values["font_scale"]), 0.85, 1.4)


func color_for(id: String, fallback: Color = Color.WHITE) -> Color:
	## Colour for a semantic colour id ("red", "blue", ...) or a hex string.
	var pal: Dictionary = OKABE_ITO if values["colorblind"] else STANDARD
	if pal.has(id):
		return pal[id]
	if id.begins_with("#"):
		return Color(id)
	return fallback


func reduced_motion() -> bool:
	return bool(values["reduced_motion"])


func left_handed() -> bool:
	return str(values["handedness"]) == "left"
