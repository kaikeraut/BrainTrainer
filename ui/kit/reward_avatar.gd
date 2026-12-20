class_name RewardAvatar
extends Control
## Frames use the same 144-unit square, with an 80-unit colour disc in the middle.
## The photo stays inside that disc so a person's own colour always shows.

var initial: String
var tint: Color
var frame: Texture2D
var photo: ProfilePhoto


func _init(id: String, level: int, diameter: float, picture: ProfilePhoto) -> void:
	var person_name := People.name_of(id) if id != "" else str(Profile.player.get("display_name", ""))
	initial = person_name.strip_edges().left(1).to_upper()
	tint = People.color_of(id)
	photo = picture
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if level >= Levels.MILESTONES[1]:
		frame = load("res://ui/rewards/%s.svg" % Levels.title(level).to_lower())
	custom_minimum_size = Vector2.ONE * UIStyle.px(diameter)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


static func current(diameter: float, level: int = Profile.level()) -> RewardAvatar:
	var id := People.current_id
	return RewardAvatar.new(id, level, diameter, ProfilePhoto.for_person(id))


func tappable(callback: Callable) -> Button:
	var button := UI.tap_area(self, callback, 0)
	button.name = "ProfilePicture"
	button.size_flags_horizontal = SIZE_SHRINK_CENTER
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.custom_minimum_size = custom_minimum_size
	return button


func _draw() -> void:
	var center := size * 0.5
	var unit := minf(size.x, size.y) / 144.0
	if frame:
		draw_circle(center, 48 * unit, Color("#101729"), true, -1, true)
	draw_circle(center, 40 * unit, tint, true, -1, true)
	if photo:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 96:
			var direction := Vector2.from_angle(TAU * i / 96.0)
			points.append(center + direction * 36.5 * unit)
			uvs.append(Vector2(0.5, 0.5) + direction * (0.5 / photo.zoom))
		draw_colored_polygon(points, Color.WHITE, uvs, photo.texture)
	else:
		var font := UIStyle.bold_font()
		var px := roundi(41 * unit)
		var y := center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
		draw_string(font, Vector2(0, y), initial if initial != "" else "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, px, UIStyle.GROUND)
	if frame:
		var extent := Vector2.ONE * 72 * unit
		draw_texture_rect(frame, Rect2(center - extent, extent * 2), false)
