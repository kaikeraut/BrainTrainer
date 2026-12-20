extends Control

var portrait: TextureRect
var question: Label

static func picture(id: int, height: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture = load("res://ui/faces/%d.svg" % id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * UIStyle.px(height)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

func _ready() -> void:
	var col := UI.vbox(6)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(col)
	var center := CenterContainer.new()
	center.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(center)
	portrait = picture(0, 170)
	center.add_child(portrait)
	question = UI.label("", "Heading", true, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(question)

func set_stimulus(stim: Dictionary) -> void:
	portrait.texture = load("res://ui/faces/%d.svg" % stim.face)
	question.text = "What's their name?" if stim.key == "name" else "Which fact goes with this face?"
