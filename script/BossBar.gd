extends CanvasLayer

# Bar darah boss di atas layar (seperti Ender Dragon): nama boss di atas, bar lebar di tengah.
# Nilainya dibaca langsung dari boss tiap frame, jadi tidak perlu diubah di script boss.

const FONT = preload("res://asset/fonts/PressStart2P-Regular.ttf")
const BAR_SIZE = Vector2(520, 16)
const FILL_COLOR = Color8(214, 52, 120)
const TRAIL_COLOR = Color8(255, 230, 240)
const BACK_COLOR = Color(0.06, 0.03, 0.10, 0.85)
const BORDER_COLOR = Color8(20, 10, 30)

var boss: Node
var hp_prop := ""
var max_prop := ""

var root: Control
var name_label: Label
var fill: ColorRect
var trail: ColorRect
var shown_ratio := 1.0
var trail_ratio := 1.0
var revealed := false   # bar baru muncul setelah boss kena hit pertama


func _ready() -> void:
	layer = 20
	_build()


# mulai menampilkan boss; hp_prop / max_prop = nama variabel HP di script boss
func set_boss(b: Node, display_name: String, hp: String, max_hp: String) -> void:
	boss = b
	hp_prop = hp
	max_prop = max_hp
	name_label.text = display_name
	shown_ratio = _ratio()
	trail_ratio = shown_ratio
	revealed = false
	root.visible = false
	set_process(true)


func _reveal() -> void:
	revealed = true
	root.visible = true
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.3)


func clear() -> void:
	boss = null
	revealed = false
	root.visible = false


func _ratio() -> float:
	if not is_instance_valid(boss):
		return 0.0
	var m: float = boss.get(max_prop)
	if m <= 0.0:
		return 0.0
	return clampf(float(boss.get(hp_prop)) / m, 0.0, 1.0)


func _process(delta: float) -> void:
	if not revealed:
		# tunggu sampai darah boss berkurang (kena hit pertama)
		if is_instance_valid(boss) and _ratio() < 1.0:
			trail_ratio = 1.0
			_reveal()
		return
	if not root.visible:
		return
	if not is_instance_valid(boss):
		# boss sudah hilang: bar kosong lalu memudar
		shown_ratio = 0.0
		trail_ratio = move_toward(trail_ratio, 0.0, delta)
		_update_bars()
		if trail_ratio <= 0.0:
			var tw := create_tween()
			tw.tween_property(root, "modulate:a", 0.0, 0.5)
			tw.tween_callback(clear)
			set_process(false)
			await tw.finished
			set_process(true)
		return
	shown_ratio = _ratio()
	# jejak putih menyusul pelan di belakang bar merah (kelihatan berapa damage yang masuk)
	if trail_ratio > shown_ratio:
		trail_ratio = move_toward(trail_ratio, shown_ratio, delta * 0.4)
	else:
		trail_ratio = shown_ratio
	_update_bars()


func _update_bars() -> void:
	fill.size.x = BAR_SIZE.x * shown_ratio
	trail.size.x = BAR_SIZE.x * trail_ratio


func _build() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.offset_left = -BAR_SIZE.x / 2
	root.offset_right = BAR_SIZE.x / 2
	root.offset_top = 14
	root.offset_bottom = 60
	root.visible = false
	add_child(root)

	name_label = Label.new()
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	name_label.add_theme_constant_override("outline_size", 6)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size = Vector2(BAR_SIZE.x, 18)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(name_label)

	# bingkai gelap
	var border := ColorRect.new()
	border.color = BORDER_COLOR
	border.position = Vector2(-3, 22 - 3)
	border.size = BAR_SIZE + Vector2(6, 6)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(border)

	var back := ColorRect.new()
	back.color = BACK_COLOR
	back.position = Vector2(0, 22)
	back.size = BAR_SIZE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(back)

	trail = ColorRect.new()
	trail.color = TRAIL_COLOR
	trail.position = back.position
	trail.size = BAR_SIZE
	trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(trail)

	fill = ColorRect.new()
	fill.color = FILL_COLOR
	fill.position = back.position
	fill.size = BAR_SIZE
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fill)

	# kilau tipis di bagian atas bar
	var shine := ColorRect.new()
	shine.color = Color(1, 1, 1, 0.18)
	shine.position = back.position
	shine.size = Vector2(BAR_SIZE.x, 4)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shine)
