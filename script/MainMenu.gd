extends Control 

const MenuStyle = preload("res://script/MenuStyle.gd")
const OPTIONS_SCRIPT = preload("res://script/OptionsMenu.gd")
var options: Control

func _ready() -> void:
	_apply_kenzie_design()
	$BGM.bus = &"Music"
	$ClickSFX.bus = &"SFX"
	options = Control.new()
	options.set_script(OPTIONS_SCRIPT)
	options.visible = false
	add_child(options)
	options.closed.connect(func(): $MenuContainer.visible = true)
	$MenuContainer/Button2.pressed.connect(_on_option_pressed)

func _on_button_pressed() -> void:
	$ClickSFX.play()
	await $ClickSFX.finished
	get_tree().change_scene_to_file("res://scene/game.tscn")

func _on_option_pressed() -> void:
	$ClickSFX.play()
	$MenuContainer.visible = false
	options.open()

func _on_button_3_pressed() -> void:
	$ClickSFX.play()
	await $ClickSFX.finished
	get_tree().quit()


# tampilan main menu pakai aset Kenzie (asset/menu button)
func _apply_kenzie_design() -> void:
	# background: MenuBG (384x216) diperbesar 3x = pas layar 1152x648
	var bg := TextureRect.new()
	bg.texture = load("res://asset/menu button/MenuBG.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	move_child(bg, $Background.get_index() + 1)

	# judul: ganti label teks dengan gambar TITLE
	$Label.visible = false
	var title := TextureRect.new()
	title.texture = load("res://asset/menu button/TITLE.png")
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # gambar resolusi tinggi, diperkecil halus
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.size = Vector2(480, 480)
	title.position = Vector2((get_viewport_rect().size.x - 480) / 2.0, -115)
	add_child(title)
	move_child(title, bg.get_index() + 1)

	# tombol
	MenuStyle.skin($MenuContainer/Button, "StartButton.png")
	MenuStyle.skin($MenuContainer/Button2, "OptionButton.png")
	MenuStyle.skin($MenuContainer/Button3, "ExitButton.png")
	$MenuContainer.add_theme_constant_override("separation", 8)
	$MenuContainer.alignment = BoxContainer.ALIGNMENT_CENTER
	$MenuContainer.offset_top = -40
	$MenuContainer.offset_bottom = 260
