extends Control

# panel Option: atur volume Music dan Sound (0 - 100). Dipakai di main menu & pause menu

signal closed

const CLICK = preload("res://asset/music/menu/Touch Menu.wav")
const BACK = preload("res://asset/music/menu/Back Touch menu.wav")

var sfx_player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = &"SFX"
	add_child(sfx_player)

	# latar gelap transparan, sekaligus menahan klik ke belakang
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(380, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := Label.new()
	title.text = "Option"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	_add_slider_row(box, "Music", Settings.music_volume, Settings.set_music_volume, false)
	_add_slider_row(box, "Sound", Settings.sfx_volume, Settings.set_sfx_volume, true)

	var note := Label.new()
	note.text = "Pengaturan tersimpan otomatis"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 12)
	note.modulate = Color(1, 1, 1, 0.6)
	box.add_child(note)

	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(_on_back)
	box.add_child(back)


# satu baris: nama | garis slider | angka
func _add_slider_row(parent: Control, label_text: String, value: float, setter: Callable, preview_sound: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(70, 0)
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var number := Label.new()
	number.text = str(int(value))
	number.custom_minimum_size = Vector2(40, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)

	slider.value_changed.connect(func(v):
		number.text = str(int(v))
		setter.call(v))

	# slider Sound: bunyikan contoh suara setelah digeser, biar kedengeran volumenya
	if preview_sound:
		slider.drag_ended.connect(func(_changed): _play(CLICK))


func _play(stream: AudioStream) -> void:
	sfx_player.stream = stream
	sfx_player.play()


func _on_back() -> void:
	_play(BACK)
	visible = false
	closed.emit()


func open() -> void:
	visible = true


# Esc di dalam Option = kembali
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_back()
