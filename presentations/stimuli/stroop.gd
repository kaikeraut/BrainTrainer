extends "res://presentations/stimuli/text.gd"
## kind "stroop": stim.word in stim.ink color.

const INKS := {"red": Color(0.93, 0.25, 0.25), "green": Color(0.25, 0.8, 0.35), "blue": Color(0.3, 0.5, 0.98), "yellow": Color(0.98, 0.85, 0.2), "grey": Color(0.55, 0.55, 0.58)}


func set_stimulus(stim: Dictionary) -> void:
	super.set_stimulus({"text": str(stim.get("word", "")).to_upper(), "color": Settings.color_for(str(stim.get("ink", "grey")), INKS.get(str(stim.get("ink", "grey")), Color.WHITE)), "font_size": 110, "prompt": "Tap the INK colour"})
