extends Node
## Autoload "Brand": applies the Avadhan theme (dark only) to every window and
## sets the clear colour so no grey shows between scenes.

const NAME := "Avadhan"
const TAGLINE := "Tune your mind"


func _ready() -> void:
	get_tree().root.theme = UIStyle.theme()
	RenderingServer.set_default_clear_color(UIStyle.GROUND)


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.6.0"))
