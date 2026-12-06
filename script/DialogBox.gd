extends CanvasLayer

# Kotak dialog di bawah layar (gaya Genshin): wajah di kiri, nama di atas teks.
# Pembicara yang belum dikenal ("silhouette": true) wajahnya tampil hitam.
#
# Pakai:  await dialog.say([[speaker, "teks"], ...])
# speaker = Dictionary { "name": String, "face": Texture2D atau null }

const FONT = preload("res://asset/fonts/PressStart2P-Regular.ttf")
const NAME_COLOR = Color8(255, 214, 102)
const TEXT_COLOR = Color8(236, 233, 245)
const BOX_COLOR = Color(0.04, 0.03, 0.10, 0.82)
const CHAR_DELAY = 0.025   # kecepatan efek mengetik

var box: Control
var face_rect: TextureRect
var face_frame: Panel
var name_label: Label
var text_label: Label
var next_hint: Label

var typing := false
var waiting_input := false
var aborted := false
var type_tween: Tween


func _ready() -> void:
	layer = 30
	_build()


func is_open() -> bool:
	return box.visible


func say(lines: Array) -> void:
	aborted = false
	box.visible = true
	for line in lines:
		if aborted:
			break
		_set_speaker(line[0])
		await _type(line[1])
	box.visible = false


# hentikan dialog yang sedang berjalan (misal: skip tutorial)
func abort() -> void:
	aborted = true
	waiting_input = false
	if type_tween:
		type_tween.kill()
	box.visible = false


func _set_speaker(speaker: Dictionary) -> void:
	name_label.text = speaker.get("name", "")
	var face: Texture2D = speaker.get("face")
	face_rect.texture = face
	face_rect.visible = face != null
	# tanpa wajah (narator): bingkai disembunyikan, teks geser ke kiri
	face_frame.visible = face != null
	var text_x := 210.0 if face != null else 60.0
	name_label.position.x = text_x
	text_label.position.x = text_x
	# belum memperkenalkan diri: cuma bayangan hitam
	face_rect.modulate = Color.BLACK if speaker.get("silhouette", false) else Color.WHITE


func _type(text: String) -> void:
	text_label.text = text
	text_label.visible_ratio = 0.0
	next_hint.visible = false
	typing = true
	if type_tween:
		type_tween.kill()
	type_tween = create_tween()
	type_tween.tween_property(text_label, "visible_ratio", 1.0, text.length() * CHAR_DELAY)
	type_tween.tween_callback(func(): typing = false)

	# tunggu sampai pemain menekan lanjut
	waiting_input = true
	while waiting_input and not aborted:
		await get_tree().process_frame


func _unhandled_input(event: InputEvent) -> void:
	if not box.visible:
		return
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E])
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if typing:
		# lewati efek mengetik
		type_tween.kill()
		text_label.visible_ratio = 1.0
		typing = false
	else:
		waiting_input = false


func _process(_delta: float) -> void:
	if not box.visible:
		return
	next_hint.visible = not typing and fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.4


# ---------------------------------------------------------------- tampilan

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build() -> void:
	box = Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.visible = false
	add_child(box)

	# pita gelap di bawah layar
	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = BOX_COLOR
	sb.border_color = Color(NAME_COLOR, 0.6)
	sb.border_width_top = 3
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_top = -190
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(panel)

	# bingkai wajah di kiri
	var frame := Panel.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.15, 0.12, 0.28)
	fsb.border_color = NAME_COLOR
	fsb.set_border_width_all(3)
	fsb.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", fsb)
	frame.position = Vector2(40, 25)
	frame.size = Vector2(140, 140)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(frame)
	face_frame = frame

	face_rect = TextureRect.new()
	face_rect.position = Vector2(6, 6)
	face_rect.size = Vector2(128, 128)
	face_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(face_rect)

	# nama di atas teks
	name_label = _label(20, NAME_COLOR)
	name_label.position = Vector2(210, 30)
	panel.add_child(name_label)

	text_label = _label(16, TEXT_COLOR)
	text_label.position = Vector2(210, 72)
	text_label.anchor_right = 1.0
	text_label.offset_right = -60
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_constant_override("line_spacing", 10)
	panel.add_child(text_label)

	next_hint = _label(12, Color(1, 1, 1, 0.8))
	next_hint.text = "klik / spasi  >"
	next_hint.anchor_left = 1.0
	next_hint.anchor_right = 1.0
	next_hint.anchor_top = 1.0
	next_hint.anchor_bottom = 1.0
	next_hint.offset_left = -230
	next_hint.offset_top = -36
	panel.add_child(next_hint)
