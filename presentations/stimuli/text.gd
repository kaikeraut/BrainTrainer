extends Control
## kind "text": stim.text (String), optional stim.color (Color or hex string), stim.font_size, stim.prompt,
## stim.wrap (v2 item 4: a Listening question wraps onto more lines, with a margin each side).

var label: Label
var prompt: Label


func _ready() -> void:
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y = 10
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 28)
	add_child(prompt)
	label = Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 96)
	add_child(label)


func set_stimulus(stim: Dictionary) -> void:
	if label == null:
		_ready()
	label.text = str(stim.get("text", ""))
	label.add_theme_font_size_override("font_size", int(stim.get("font_size", 96)))
	var wrap := bool(stim.get("wrap", false))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.offset_left = UIStyle.px(24) if wrap else 0.0
	label.offset_right = -UIStyle.px(24) if wrap else 0.0
	var c = stim.get("color", null)
	label.add_theme_color_override("font_color", Color(c) if c != null else Color.WHITE)
	prompt.text = str(stim.get("prompt", ""))
