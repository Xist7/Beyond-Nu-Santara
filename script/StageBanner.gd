extends CanvasLayer

# banner "STAGE I" - "STAGE V" saat masuk stage (desain Kenzie, font Press Start 2P)

const FONT = preload("res://asset/fonts/PressStart2P-Regular.ttf")
# nama tempat tiap stage (stage 1-3 di Bimu, 4-5 di Santara)
const ROMAN = ["I", "II", "III", "IV", "V"]
const STAGE_NAMES = ["GERBANG BIMU", "PANTAI BIMU", "AWAN BIMU", "LUAR ANGKASA", "ISTANA SANTARA"]
const BAR_COLOR = Color8(61, 43, 110)      # ungu
const BORDER_COLOR = Color8(9, 5, 23)      # garis gelap atas-bawah
const TEXT_COLOR = Color8(220, 217, 229)
const BAR_OPACITY = 0.7                   # transparansi pita (1 = penuh, 0 = hilang)
const BAR_HEIGHT = 84.0
const BORDER = 10.0

var root: Control
var label: Label
var tween: Tween

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)

	# garis gelap atas, pita ungu, garis gelap bawah (tidak bertumpuk, biar transparannya rata)
	var half := BAR_HEIGHT / 2
	_add_strip(-half - BORDER, -half, Color(BORDER_COLOR, BAR_OPACITY))
	_add_strip(-half, half, Color(BAR_COLOR, BAR_OPACITY))
	_add_strip(half, half + BORDER, Color(BORDER_COLOR, BAR_OPACITY))

	label = Label.new()
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_band(label, BAR_HEIGHT)
	root.add_child(label)


# satu strip warna selebar layar, top/bottom relatif ke tengah layar
func _add_strip(top: float, bottom: float, color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.anchor_right = 1.0
	rect.anchor_top = 0.5
	rect.anchor_bottom = 0.5
	rect.offset_top = top
	rect.offset_bottom = bottom
	root.add_child(rect)


# pita selebar layar di tengah vertikal
func _center_band(node: Control, height: float) -> void:
	node.anchor_left = 0.0
	node.anchor_right = 1.0
	node.anchor_top = 0.5
	node.anchor_bottom = 0.5
	node.offset_top = -height / 2
	node.offset_bottom = height / 2


func show_stage(stage: int) -> void:
	# banner selalu "STAGE I" - "STAGE V"; nama tempat (STAGE_NAMES) cukup disebut di dialog
	label.text = "STAGE " + ROMAN[clamp(stage - 1, 0, ROMAN.size() - 1)]
	if tween:
		tween.kill()

	root.visible = true
	root.pivot_offset = root.size / 2
	root.scale = Vector2(1, 0)          # mulai dari garis tipis
	root.modulate.a = 1.0
	label.modulate.a = 0.0

	tween = create_tween()
	# 1. pita membuka ke atas-bawah
	tween.tween_property(root, "scale:y", 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 2. tulisan muncul
	tween.tween_property(label, "modulate:a", 1.0, 0.25)
	# 3. tahan sebentar
	tween.tween_interval(1.4)
	# 4. pita menutup lalu hilang
	tween.tween_property(root, "scale:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): root.visible = false)
