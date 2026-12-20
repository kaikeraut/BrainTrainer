extends Control
## A private draft until Save. Leaving with Cancel or Android Back discards it.

var person_id: String
var preview: RewardAvatar
var zoom: HSlider
var remove_button: Button
var error: Label
var picker: FileDialog


func _ready() -> void:
	person_id = People.current_id
	var col := UI.screen(self, "", 30)
	col.add_child(UI.label(People.name_of(person_id) + " · Profile", "Eyebrow", true))
	col.add_child(UI.header_row("Profile photo", null, go_back))
	preview = RewardAvatar.current(186)
	col.add_child(preview)
	col.add_child(UI.label(Levels.caption(Profile.level()), "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER))
	var controls := UI.hbox(12)
	controls.add_child(UI.label("Zoom", "Small"))
	zoom = HSlider.new()
	zoom.min_value = 1.0
	zoom.max_value = ProfilePhoto.MAX_ZOOM
	zoom.step = 0.05
	zoom.add_theme_stylebox_override("slider", UIStyle.box(UIStyle.BORDER, 4, Color.TRANSPARENT, 0, 0, 3))
	for style in ["grabber_area", "grabber_area_highlight"]:
		zoom.add_theme_stylebox_override(style, UIStyle.box(UIStyle.ACCENT, 4, Color.TRANSPARENT, 0, 0, 3))
	var thumb := preload("res://ui/rewards/zoom_thumb.svg")
	zoom.add_theme_icon_override("grabber", thumb)
	zoom.add_theme_icon_override("grabber_highlight", thumb)
	zoom.custom_minimum_size.y = UIStyle.px(44)
	zoom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom.value_changed.connect(_zoom)
	controls.add_child(zoom)
	var rotate := UI.button("Rotate", "Chip", 44, _rotate)
	controls.add_child(rotate)
	col.add_child(controls)
	zoom.mouse_filter = Control.MOUSE_FILTER_STOP   # keep a sideways drag on the slider
	col.add_child(UI.secondary("Choose from gallery", _choose))
	error = UI.error_label()
	col.add_child(error)
	remove_button = UI.secondary("Remove photo", func(): _set_photo(null))
	remove_button.add_theme_color_override("font_color", UIStyle.ERROR)
	col.add_child(remove_button)
	col.add_child(UI.label("Your photo is visible on Who's playing. A small copy is saved on this device.", "Small", true))
	var actions := UI.hbox(10)
	actions.add_child(UI.secondary("Cancel", go_back))
	actions.add_child(UI.primary("Save", _save))
	col.add_child(actions)
	_set_photo(preview.photo)


func _set_photo(photo: ProfilePhoto) -> void:
	preview.photo = photo
	preview.queue_redraw()
	zoom.get_parent().visible = photo != null
	remove_button.visible = photo != null
	zoom.set_value_no_signal(photo.zoom if photo else 1.0)
	UI.set_error(error, "")


func _zoom(value: float) -> void:
	if preview.photo:
		preview.photo.zoom = value
		preview.queue_redraw()


func _rotate() -> void:
	var photo := preview.photo
	if photo:
		photo.pixels.rotate_90(CLOCKWISE)
		photo.pixels.generate_mipmaps()
		photo.texture.update(photo.pixels)
		preview.queue_redraw()


func _choose() -> void:
	if not picker:
		picker = FileDialog.new()
		picker.access = FileDialog.ACCESS_FILESYSTEM
		picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		picker.use_native_dialog = true
		picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Photos;image/png,image/jpeg,image/webp"])
		picker.file_selected.connect(_selected)
		add_child(picker)
	picker.popup_file_dialog()


func _selected(path: String) -> void:
	var photo := ProfilePhoto.from_file(path)
	if photo == null:
		UI.set_error(error, "Can't open this photo. Choose a JPG, PNG or WebP up to 20 MB.")
		return
	_set_photo(photo)


func _save() -> void:
	if ProfilePhoto.save(person_id, preview.photo):
		go_back()
	else:
		UI.set_error(error, "Couldn't save your photo. Please try again.")


func go_back() -> void:
	UI.go_to("res://ui/profile.tscn")
