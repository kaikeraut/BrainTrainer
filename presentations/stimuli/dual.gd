extends Control
## kind "dual": stim.letter in the top half and stim.digit in the bottom half,
## shown together. Optional stim.prompt. Never reads stim.expected.

const PANEL_TOP := Color(0.17, 0.21, 0.30)
const PANEL_BOTTOM := Color(0.20, 0.18, 0.27)
const DIVIDER := Color(0.45, 0.48, 0.58)

var prompt: Label
var top_label: Label
var bottom_label: Label


func _ready() -> void:
	if prompt != null:
		return
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y = 6
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 24)
	add_child(prompt)
	top_label = Label.new()
	top_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_label.anchor_bottom = 0.5
	top_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_label.add_theme_font_size_override("font_size", 120)
	add_child(top_label)
	bottom_label = Label.new()
	bottom_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom_label.anchor_top = 0.5
	bottom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom_label.add_theme_font_size_override("font_size", 120)
	add_child(bottom_label)


func set_stimulus(stim: Dictionary) -> void:
	if prompt == null:
		_ready()
	prompt.text = str(stim.get("prompt", ""))
	top_label.text = str(stim.get("letter", ""))
	bottom_label.text = str(stim.get("digit", ""))
	queue_redraw()


func clear_stimulus() -> void:
	## Round 8: the two boxes stay; only the letter and the number go.
	if prompt == null:
		_ready()
	top_label.text = ""
	bottom_label.text = ""


func _draw() -> void:
	var mid := size.y / 2.0
	var inset := 24.0
	draw_rect(Rect2(inset, 40.0, size.x - 2.0 * inset, mid - 48.0), PANEL_TOP, true)
	draw_rect(Rect2(inset, mid + 8.0, size.x - 2.0 * inset, mid - 16.0), PANEL_BOTTOM, true)
	draw_line(Vector2(inset, mid), Vector2(size.x - inset, mid), DIVIDER, 3.0)
