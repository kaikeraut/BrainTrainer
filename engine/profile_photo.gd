class_name ProfilePhoto
extends RefCounted
## Only the resized square and zoom stay in the person's folder. No gallery
## path, access grant, EXIF metadata or original full-size file is needed later.

const EDGE := 512
const MAX_BYTES := 20 * 1024 * 1024
const MAX_ZOOM := 2.5

var pixels: Image
var texture: ImageTexture
var zoom := 1.0


func _init(image: Image) -> void:
	pixels = image
	pixels.generate_mipmaps()
	texture = ImageTexture.create_from_image(pixels)


static func from_file(path: String) -> ProfilePhoto:
	# A native picker can return a path without a recognizable extension.
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var length := f.get_length()
	if length < 12 or length > MAX_BYTES:
		return null
	var bytes := f.get_buffer(length)
	f.close()
	if bytes.size() < 12:
		return null
	var image := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xff and bytes[1] == 0xd8:
		err = image.load_jpg_from_buffer(bytes)
	elif bytes.decode_u32(0) == 0x474e5089:
		err = image.load_png_from_buffer(bytes)
	elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		err = image.load_webp_from_buffer(bytes)
	if err != OK or image.is_empty():
		return null
	var side := mini(image.get_width(), image.get_height())
	var square := Vector2i(side, side)
	image = image.get_region(Rect2i((image.get_size() - square) / 2, square))
	if side > EDGE:
		image.resize(EDGE, EDGE, Image.INTERPOLATE_BILINEAR)
	return ProfilePhoto.new(image)


static func for_person(id: String) -> ProfilePhoto:
	if id == "" or People.find(id).is_empty():
		return null
	var path := People.dir_of(id) + "/photo.json"
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("image") is String:
		return null
	var image := Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(data["image"])) != OK:
		return null
	var photo := ProfilePhoto.new(image)
	photo.zoom = clampf(float(data.get("zoom", 1.0)), 1.0, MAX_ZOOM)
	return photo


static func save(id: String, photo: ProfilePhoto) -> bool:
	if id == "" or id != People.current_id or People.find(id).is_empty():
		return false
	var path := People.dir_of(id) + "/photo.json"
	if photo == null:
		return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK
	var image := photo.pixels.save_png_to_buffer()
	if image.is_empty():
		return false
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(JSON.stringify({"image": Marshalls.raw_to_base64(image), "zoom": photo.zoom}))
	file.close()
	if written and DirAccess.rename_absolute(tmp, path) == OK:
		return true
	DirAccess.remove_absolute(tmp)
	return false
