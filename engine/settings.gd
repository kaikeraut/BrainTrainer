extends Node
## Comfort settings (F12). Stored next to the data, never in trial rows.
##   reduced_motion  bool          presentations skip flashes and animated feedback
##   handedness      "right"|"left" option rows mirrored for left-handed play
##   sound           bool          feedback sounds (no audio assets yet; flag only)
## Text size and the colour-blind palette were removed on 2026-12-13 (user decision,
## scope change log): every colour-coded stimulus and its button use STANDARD.

const FILE := "settings"
const DEFAULTS := {"reduced_motion": false, "handedness": "right", "sound": true}
const STANDARD := {"red": Color(0.93, 0.25, 0.25), "green": Color(0.25, 0.8, 0.35), "blue": Color(0.3, 0.5, 0.98), "yellow": Color(0.98, 0.85, 0.2), "grey": Color(0.55, 0.55, 0.58)}

var values: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	load_state()


func load_state() -> void:
	## Keys no longer in DEFAULTS (font_scale, colorblind) are dropped on the next save.
	var d := Store.load_json(FILE)
	values = DEFAULTS.duplicate()
	for k in DEFAULTS:
		values[k] = d.get(k, DEFAULTS[k])


func save_state() -> void:
	Store.save_json(FILE, values)


func set_value(k: String, v) -> void:
	values[k] = v
	save_state()


func get_value(k: String):
	return values.get(k, DEFAULTS.get(k))


func color_for(id: String, fallback: Color = Color.WHITE) -> Color:
	## Colour for a semantic colour id ("red", "blue", ...) or a hex string.
	if STANDARD.has(id):
		return STANDARD[id]
	if id.begins_with("#"):
		return Color(id)
	return fallback


func reduced_motion() -> bool:
	return bool(values["reduced_motion"])


func left_handed() -> bool:
	return str(values["handedness"]) == "left"
