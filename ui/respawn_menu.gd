# Tambahkan respawn_menu.tscn sebagai child di scene level, lalu panggil show_death()
# saat HP pemain habis.
extends CanvasLayer

signal respawn_requested

const Kit := preload("res://ui/menu_kit.gd")

@export_file("*.tscn") var main_menu_scene: String = "res://ui/main_menu.tscn"

var _root: Control
var _buttons: Array


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Kit.full_rect(self)
	Kit.rect(_root, Vector2.ZERO, Vector2.ZERO, Color(0.12, 0.0, 0.04, 0.86)) \
		.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var s := Kit.stage(_root)
	Kit.rect(s, Vector2(0, 160), Vector2(1152, 136), Color(0, 0, 0, 0.55))
	Kit.rect(s, Vector2(0, 160), Vector2(1152, 4), Kit.RED)
	Kit.rect(s, Vector2(0, 292), Vector2(1152, 4), Kit.RED)
	Kit.label(s, "YOU DIED", 188, 80, Kit.RED, Color("4a0714"))

	_buttons = [
		Kit.button(s, "RESPAWN", 352, _on_respawn),
		Kit.button(s, "MAIN MENU", 428, _on_main_menu),
	]
	Kit.link(_buttons)
	_root.hide()


func show_death() -> void:
	get_tree().paused = true
	_root.modulate.a = 0.0
	_root.show()
	for b in _buttons:
		b.disabled = true
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.6)
	tw.tween_callback(_enable_buttons)


func _enable_buttons() -> void:
	for b in _buttons:
		b.disabled = false
	_buttons[0].grab_focus()


func _on_respawn() -> void:
	_root.hide()
	get_tree().paused = false
	# Jika signal tidak disambungkan, level dimuat ulang.
	if respawn_requested.get_connections().is_empty():
		get_tree().reload_current_scene()
	else:
		respawn_requested.emit()


func _on_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene)
