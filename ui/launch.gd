extends Control
## Launch (frame 01): icon, name, tagline and the privacy promise while the
## profile loads. Under a second, then Welcome on first run, otherwise Home.

const HOLD_S := 0.9


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := PanelContainer.new()
	bg.theme_type_variation = "Screen"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := UI.vbox(0)
	bg.add_child(col)
	col.add_child(UI.expander())
	var center := UI.vbox(8)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	var logo := TextureRect.new()
	logo.texture = load("res://ui/brand/logo_icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(UIStyle.px(112), UIStyle.px(112))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(logo)
	center.add_child(UI.spacer(12))
	var title := UI.label(Brand.NAME, "Title", false, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_font_size_override("font_size", UIStyle.px(38))
	center.add_child(title)
	var tag := UI.label(Brand.TAGLINE, "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_color_override("font_color", UIStyle.PROGRESS)
	tag.add_theme_font_size_override("font_size", UIStyle.px(18))
	center.add_child(tag)
	col.add_child(center)
	col.add_child(UI.expander())
	var foot := UI.vbox(4)
	foot.add_child(UI.label("Loading your profile", "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	foot.add_child(UI.spacer(16))
	foot.add_child(UI.label("All your data stays on this device.", "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	foot.add_child(UI.label("No account, no upload.", "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	foot.add_child(UI.label("v" + Brand.version(), "Tiny", false, HORIZONTAL_ALIGNMENT_CENTER))
	foot.add_child(UI.spacer(28))
	col.add_child(foot)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = HOLD_S
	timer.timeout.connect(_go)
	add_child(timer)
	timer.start()


func _go() -> void:
	if get_tree().current_scene != self:
		return   # instantiated by a test, not launched
	var first := not bool(Profile.player.get("welcomed", false))
	UI.go_to("res://ui/welcome.tscn" if first else "res://ui/main.tscn")


func go_back() -> void:
	BackNav.quit_app()
