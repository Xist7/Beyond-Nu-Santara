extends Control

signal option_pressed

const Kit := preload("res://ui/menu_kit.gd")

# Pilih scene level pertama lewat Inspector.
@export_file("*.tscn") var game_scene: String = ""


func _ready() -> void:
	get_tree().paused = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var bg := TextureRect.new()
	bg.texture = load(Kit.DIR + "background.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var s := Kit.stage(Kit.full_rect(self))
	Kit.label(s, "BEYOND", 56, 40, Kit.WHITE, Kit.PURPLE)
	Kit.label(s, "NU-SANTARA", 112, 80, Kit.YELLOW, Kit.PURPLE)

	Kit.hero(s, "char_petir.png", 220, 0.0)
	Kit.hero(s, "char_zirah.png", 932, 0.3)

	var buttons := [
		Kit.button(s, "PLAY", 288, _on_play),
		Kit.button(s, "OPTION", 364, func() -> void: option_pressed.emit()),
		Kit.button(s, "QUIT", 440, func() -> void: get_tree().quit()),
	]
	Kit.link(buttons)
	buttons[0].grab_focus()


func _on_play() -> void:
	if game_scene.is_empty():
		push_warning("MainMenu: isi 'Game Scene' di Inspector.")
		return
	get_tree().change_scene_to_file(game_scene)
