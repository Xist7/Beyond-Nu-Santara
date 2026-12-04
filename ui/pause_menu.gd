# Tambahkan pause_menu.tscn sebagai child di scene level. Tekan Esc untuk buka/tutup.
extends CanvasLayer

signal option_pressed

const Kit := preload("res://ui/menu_kit.gd")

@export_file("*.tscn") var main_menu_scene: String = "res://ui/main_menu.tscn"

var _root: Control
var _first: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Kit.full_rect(self)
	Kit.rect(_root, Vector2.ZERO, Vector2.ZERO, Color(0.03, 0.02, 0.09, 0.78)) \
		.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var s := Kit.stage(_root)
	Kit.rect(s, Vector2(384, 144), Vector2(400, 384), Color(0, 0, 0, 0.45))
	Kit.rect(s, Vector2(376, 136), Vector2(400, 384), Kit.PURPLE)
	Kit.rect(s, Vector2(382, 142), Vector2(388, 372), Color("0f0a22"))
	Kit.label(s, "PAUSED", 184, 56, Kit.YELLOW, Kit.PURPLE)
	Kit.rect(s, Vector2(416, 256), Vector2(320, 4), Kit.PURPLE)

	Kit.hero(s, "char_petir.png", 200, 0.0)
	Kit.hero(s, "char_zirah.png", 952, 0.3)

	var buttons := [
		Kit.button(s, "RESUME", 288, close),
		Kit.button(s, "OPTION", 364, func() -> void: option_pressed.emit()),
		Kit.button(s, "MAIN MENU", 440, _on_main_menu),
	]
	Kit.link(buttons)
	_first = buttons[0]
	_root.hide()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _root.visible:
		close()
	elif not get_tree().paused:  # jangan buka saat layar mati sedang tampil
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func open() -> void:
	get_tree().paused = true
	_root.show()
	_first.grab_focus()


func close() -> void:
	_root.hide()
	get_tree().paused = false


func _on_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene)
