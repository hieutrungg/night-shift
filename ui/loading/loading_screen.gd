class_name LoadingScreen
extends CanvasLayer
## Covers the window while a match loads: the level builds, then waits for
## every peer before the host spawns players. Without it there is no camera
## yet and the window shows a bare grey frame that looks like a crash.

const LAYER_ON_TOP: int = 100
const ART: Texture2D = preload("res://assets/textures/generated/loading_background.png")
const THEME: Theme = preload("res://ui/menu_theme.tres")
const MARGIN: int = 72
const SITE_FONT_SIZE: int = 46
const WAIT_FONT_SIZE: int = 20


func _init(site_key: String) -> void:
	layer = LAYER_ON_TOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var background := TextureRect.new()
	background.texture = ART
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.theme = THEME
	add_child(background)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	background.add_child(column)
	_add_line(column, site_key, &"TitleLabel", SITE_FONT_SIZE)
	_add_line(column, "UI_LOADING", &"CaptionLabel", WAIT_FONT_SIZE)


func _add_line(column: VBoxContainer, key: String, variation: StringName, font_size: int) -> void:
	var label := Label.new()
	label.text = key
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", font_size)
	column.add_child(label)
