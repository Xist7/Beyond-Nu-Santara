extends Control

# panel Option: atur volume Music dan Sound (0 - 100). Dipakai di main menu & pause menu

signal closed

const CLICK = preload("res://asset/music/menu/Touch Menu.wav")
const BACK = preload("res://asset/music/menu/Back Touch menu.wav")

var sfx_player: AudioStreamPlayer
var music_slider: HSlider
var sfx_slider: HSlider
var save_button: Button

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

	music_slider = _add_slider_row(box, "Music", "Music", false)
	sfx_slider = _add_slider_row(box, "Sound", "SFX", true)

	# Save hanya aktif kalau ada perubahan
	save_button = Button.new()
	save_button.text = "Save"
	save_button.pressed.connect(_on_save)
	box.add_child(save_button)

	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(_on_back)
	box.add_child(back)

	_load_values()


# satu baris: nama | garis slider | angka
func _add_slider_row(parent: Control, label_text: String, bus_name: String, preview_sound: bool) -> HSlider:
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
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var number := Label.new()
	number.custom_minimum_size = Vector2(40, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)

	# geser = langsung kedengeran, tapi belum disimpan
	slider.value_changed.connect(func(v):
		number.text = str(int(v))
		Settings.preview_volume(bus_name, v)
		_update_save_button())

	# slider Sound: bunyikan contoh suara setelah digeser, biar kedengeran volumenya
	if preview_sound:
		slider.drag_ended.connect(func(_changed): _play(CLICK))
	return slider


# isi slider dengan nilai yang tersimpan
func _load_values() -> void:
	music_slider.value = Settings.music_volume
	sfx_slider.value = Settings.sfx_volume
	music_slider.value_changed.emit(music_slider.value)
	sfx_slider.value_changed.emit(sfx_slider.value)
	_update_save_button()


func _has_changes() -> bool:
	return music_slider.value != Settings.music_volume or sfx_slider.value != Settings.sfx_volume


func _update_save_button() -> void:
	if save_button == null:
		return
	var changed := _has_changes()
	save_button.disabled = not changed
	# ada perubahan: hijau menyala; tidak ada: redup
	save_button.modulate = Color(0.55, 1.0, 0.55) if changed else Color(1, 1, 1, 0.35)


func _on_save() -> void:
	_play(CLICK)
	Settings.save_volumes(music_slider.value, sfx_slider.value)
	_update_save_button()


func _play(stream: AudioStream) -> void:
	sfx_player.stream = stream
	sfx_player.play()


func _on_back() -> void:
	_play(BACK)
	# keluar tanpa Save: volume balik ke yang tersimpan
	if _has_changes():
		Settings.revert_volumes()
	visible = false
	closed.emit()


func open() -> void:
	visible = true
	_load_values()


# Esc di dalam Option = kembali
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_back()
