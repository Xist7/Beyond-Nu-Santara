# Fungsi bersama untuk semua menu. Ubah warna / ukuran di sini.
extends RefCounted

const DIR := "res://ui/assets/"
const BASE := Vector2(1152, 648)

const NAVY := Color("17102f")
const PURPLE := Color("6b35c4")
const YELLOW := Color("f5e532")
const WHITE := Color("f2eeff")
const RED := Color("e0394f")


static func font() -> FontFile:
	var f: FontFile = load(DIR + "nusantara_pixel.ttf")
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	return f


# Control layar penuh sebagai akar tampilan.
static func full_rect(parent: Node) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(c)
	return c


# Area desain 1152x648 yang otomatis diskalakan ke tengah layar.
static func stage(root: Control) -> Control:
	var s := Control.new()
	s.size = BASE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(s)
	var fit := func() -> void:
		var k: float = min(root.size.x / BASE.x, root.size.y / BASE.y)
		s.scale = Vector2(k, k)
		s.position = (root.size - BASE * k) / 2.0
	root.resized.connect(fit)
	fit.call()
	return s


static func rect(parent: Control, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func sprite(parent: Control, file: String, pos: Vector2, zoom: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(DIR + file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = pos
	t.size = t.texture.get_size() * zoom
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


# Karakter berdiri di atas pijakan, dengan animasi naik-turun halus.
static func hero(parent: Control, file: String, center_x: float, delay: float) -> void:
	sprite(parent, "platform.png", Vector2(center_x - 156, 560), 6)
	var tex: Texture2D = load(DIR + file)
	var pos := Vector2(center_x - floorf(tex.get_width() / 2.0) * 6, 572 - tex.get_height() * 6)
	var h := sprite(parent, file, pos, 6)
	var tw := h.create_tween().set_loops()
	tw.tween_interval(0.6 + delay)
	tw.tween_property(h, "position:y", pos.y - 6, 0.0)
	tw.tween_interval(0.6)
	tw.tween_property(h, "position:y", pos.y, 0.0)


static func label(parent: Control, text: String, y: float, font_size: int, color: Color, shadow: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, y)
	l.size = Vector2(BASE.x, font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", shadow)
	var off := int(font_size / 8.0)
	l.add_theme_constant_override("shadow_offset_x", off)
	l.add_theme_constant_override("shadow_offset_y", off)
	parent.add_child(l)
	return l


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(4)
	b.shadow_color = Color(0, 0, 0, 0.45)
	b.shadow_size = 1
	b.shadow_offset = Vector2(5, 5)
	return b


static func button(parent: Control, text: String, y: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(416, y)
	b.size = Vector2(320, 56)
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", WHITE)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, NAVY)
	b.add_theme_color_override("font_disabled_color", WHITE)
	b.add_theme_stylebox_override("disabled", _box(NAVY, PURPLE))
	b.add_theme_stylebox_override("normal", _box(NAVY, PURPLE))
	b.add_theme_stylebox_override("hover", _box(YELLOW, WHITE))
	b.add_theme_stylebox_override("pressed", _box(YELLOW.darkened(0.2), WHITE))
	b.add_theme_stylebox_override("focus", _box(YELLOW, WHITE))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


# Agar panah atas/bawah berputar di antara tombol.
static func link(buttons: Array) -> void:
	for i in buttons.size():
		var b: Button = buttons[i]
		var up: Button = buttons[(i - 1 + buttons.size()) % buttons.size()]
		var down: Button = buttons[(i + 1) % buttons.size()]
		b.focus_neighbor_top = b.get_path_to(up)
		b.focus_neighbor_bottom = b.get_path_to(down)
