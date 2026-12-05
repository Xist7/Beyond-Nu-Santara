extends Control

# menu pause (tombol Esc): Continue, Restart, Option, Main Menu

const CLICK = preload("res://asset/music/menu/Touch Menu.wav")
const BACK = preload("res://asset/music/menu/Back Touch menu.wav")
const MenuStyle = preload("res://script/MenuStyle.gd")
const OPTIONS_SCRIPT = preload("res://script/OptionsMenu.gd")

var sfx_player: AudioStreamPlayer
var options: Control
var menu_box: Control
var confirm_box: Control
var confirm_label: Label
var confirm_action: Callable

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = &"SFX"
	add_child(sfx_player)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# susunan sama seperti main menu, tapi Play diganti Continue + Restart
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(380, 0)
	center.add_child(box)
	menu_box = center

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	box.add_theme_constant_override("separation", 8)
	box.add_child(MenuStyle.make("ResumeButton.png", _on_continue))
	box.add_child(MenuStyle.make("RestartButton.png", func(): _ask("Restart level ini?
Progress dan upgrade akan hilang.", _on_restart)))
	box.add_child(MenuStyle.make("OptionButton.png", _on_option))
	box.add_child(MenuStyle.make("MainMenuButton.png", func(): _ask("Kembali ke Main Menu?
Progress akan hilang.", _on_main_menu)))

	_build_confirm()

	options = Control.new()
	options.set_script(OPTIONS_SCRIPT)
	options.visible = false
	add_child(options)
	options.closed.connect(func(): menu_box.visible = true)


func _add_button(parent: Control, text: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(callback)
	parent.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if options.visible:
		return   # Esc ditangani panel Option (kembali)
	if confirm_box.visible:
		get_viewport().set_input_as_handled()
		_cancel_confirm()
		return
	if visible:
		get_viewport().set_input_as_handled()
		_on_continue()
	elif _can_pause():
		get_viewport().set_input_as_handled()
		open()


# jangan pause saat death menu / pilih kartu upgrade / game memang sedang di-pause
func _can_pause() -> bool:
	var game = get_tree().current_scene
	if get_tree().paused:
		return false
	if game.has_node("UI/DeathMenu") and game.get_node("UI/DeathMenu").visible:
		return false
	if game.has_node("Player") and game.get_node("Player").is_dead:
		return false
	return true


func open() -> void:
	visible = true
	menu_box.visible = true
	confirm_box.visible = false
	get_tree().paused = true


func _play(stream: AudioStream) -> void:
	sfx_player.stream = stream
	sfx_player.play()


func _on_continue() -> void:
	_play(CLICK)
	visible = false
	get_tree().paused = false


# ulang level yang sedang dimainkan dari awal
func _on_restart() -> void:
	_play(CLICK)
	await sfx_player.finished
	Settings.restart_level = get_tree().current_scene.current_level
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_option() -> void:
	_play(CLICK)
	menu_box.visible = false
	options.open()


func _on_main_menu() -> void:
	_play(BACK)
	await sfx_player.finished
	Settings.restart_level = 1
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scene/Main menu.tscn")


# kotak konfirmasi "Are you sure?" sebelum Restart / Main Menu
func _build_confirm() -> void:
	confirm_box = CenterContainer.new()
	confirm_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_box.visible = false
	add_child(confirm_box)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	style.border_color = Color(0.85, 0.85, 0.95)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	confirm_box.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Are you sure?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)

	confirm_label = Label.new()
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label.modulate = Color(1, 1, 1, 0.8)
	box.add_child(confirm_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)

	var yes := Button.new()
	yes.text = "Yes"
	yes.custom_minimum_size = Vector2(110, 36)
	yes.pressed.connect(func(): confirm_action.call())
	row.add_child(yes)

	var no := Button.new()
	no.text = "No"
	no.custom_minimum_size = Vector2(110, 36)
	no.pressed.connect(_cancel_confirm)
	row.add_child(no)


func _ask(message: String, action: Callable) -> void:
	_play(CLICK)
	confirm_label.text = message
	confirm_action = action
	menu_box.visible = false
	confirm_box.visible = true


func _cancel_confirm() -> void:
	_play(BACK)
	confirm_box.visible = false
	menu_box.visible = true
