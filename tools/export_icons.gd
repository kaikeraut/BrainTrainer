extends SceneTree
## Renders the brand SVGs in ui/brand/ to the PNGs that the Android export (launcher
## icons) and the boot splash use. Regenerate the SVGs first with
## tools/make_brand_svgs.py, then run:
##   godot --headless --path . --script res://tools/export_icons.gd

const JOBS := [
	["res://ui/brand/android_foreground.svg", "res://ui/brand/android/foreground_432.png", 432],
	["res://ui/brand/android_background.svg", "res://ui/brand/android/background_432.png", 432],
	["res://ui/brand/android_monochrome.svg", "res://ui/brand/android/monochrome_432.png", 432],
	["res://ui/brand/android_legacy.svg", "res://ui/brand/android/main_192.png", 192],
	["res://ui/brand/logo_icon.svg", "res://ui/brand/splash_256.png", 256],
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ui/brand/android"))
	var re := RegEx.new()
	re.compile("width=\"(\\d+)\"")
	var failed := false
	for j in JOBS:
		var text := FileAccess.get_file_as_string(j[0])
		var m := re.search(text)
		var base := float(m.get_string(1)) if m else 512.0
		var img := Image.new()
		var err := img.load_svg_from_string(text, float(j[2]) / base)
		if err != OK:
			printerr("cannot render ", j[0])
			failed = true
			continue
		img.save_png(ProjectSettings.globalize_path(j[1]))
		print("wrote ", j[1], " ", img.get_size())
	quit(1 if failed else 0)
