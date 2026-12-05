# helper tampilan menu: ubah Button biasa jadi tombol gambar aset Kenzie (asset/menu button)

const BUTTON_DIR = "res://asset/menu button/"
const BUTTON_SCALE = 2.0   # skala bulat supaya pixel art tetap tajam


# pasang gambar ke Button yang sudah ada (sinyal pressed tetap jalan)
static func skin(button: Button, image_name: String) -> void:
	var tex: Texture2D = load(BUTTON_DIR + image_name)
	button.text = ""
	button.icon = tex
	button.expand_icon = true
	button.flat = true
	button.custom_minimum_size = tex.get_size() * BUTTON_SCALE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pivot_offset = button.custom_minimum_size / 2
	button.focus_mode = Control.FOCUS_NONE
	for style in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())

	# efek hover: lebih terang + sedikit membesar; ditekan: agak gelap
	button.mouse_entered.connect(func():
		button.modulate = Color(1.25, 1.25, 1.25)
		button.scale = Vector2(1.05, 1.05))
	button.mouse_exited.connect(func():
		button.modulate = Color.WHITE
		button.scale = Vector2.ONE)
	button.button_down.connect(func(): button.modulate = Color(0.8, 0.8, 0.8))
	button.button_up.connect(func(): button.modulate = Color.WHITE)


# bikin Button baru yang langsung pakai gambar
static func make(image_name: String, callback: Callable) -> Button:
	var b := Button.new()
	skin(b, image_name)
	b.pressed.connect(callback)
	return b
