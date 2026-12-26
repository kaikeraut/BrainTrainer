extends Control
## About (added 13 Dec, user decision): the mark, name, tagline, version, the
## privacy promise and the developer. Tapping the address opens the mail app.

const DEVELOPER := "Vineet Prakash Singh"
const EMAIL := "kaikeraut@gmail.com"


func _ready() -> void:
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("About", null, go_back))
	var brand := UI.card(col, "Card", 6)
	var logo := TextureRect.new()
	logo.texture = load("res://ui/brand/logo_icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(UIStyle.px(88), UIStyle.px(88))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	brand.add_child(logo)
	brand.add_child(UI.spacer(6))
	brand.add_child(UI.label(Brand.NAME, "Title", false, HORIZONTAL_ALIGNMENT_CENTER))
	var tag := UI.label(Brand.TAGLINE, "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_color_override("font_color", UIStyle.PROGRESS)
	brand.add_child(tag)
	brand.add_child(UI.label("Version " + Brand.version(), "Small", false, HORIZONTAL_ALIGNMENT_CENTER))

	var privacy := UI.card(col, "Card", 6)
	var pr := UI.hbox(12)
	pr.add_child(UI.icon("shield", UIStyle.ACCENT, 22))
	pr.add_child(UI.label("All your data stays on this device. No account, no upload.", "Body", true))
	privacy.add_child(pr)

	col.add_child(UI.label("Developer", "Eyebrow"))
	var dev := UI.card(col, "Card", 8)
	dev.add_child(UI.label(DEVELOPER, "Subheading"))
	var mail := UI.button(EMAIL, "TextLink", 40, func(): OS.shell_open("mailto:" + EMAIL))
	mail.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mail.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dev.add_child(mail)
	var software := UI.card(col)
	software.add_child(UI.label("Third-party software", "Subheading"))
	software.add_child(UI.label("Godot SQLite 4.8", "Body"))
	var license_text := FileAccess.get_file_as_string("res://addons/godot-sqlite/LICENSE.md")
	software.add_child(UI.label(license_text, "Small", true))


func go_back() -> void:
	UI.go_to("res://ui/settings.tscn")
